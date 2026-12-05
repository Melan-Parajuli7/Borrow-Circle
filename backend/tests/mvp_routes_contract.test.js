const { test } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

test("Express feature controllers and routes validate cleanly", () => {
  const ctrlSrc = fs.readFileSync(
    path.join(__dirname, "../src/controllers/features.controllers.js"),
    "utf8",
  );
  // Syntax check controller source without requiring external node_modules
  new vm.Script(ctrlSrc, { filename: "features.controllers.js" });
  for (const fn of [
    "exports.uploadStudentId",
    "exports.getBlockedUsers",
    "exports.getUserTrust",
    "exports.reportUser",
    "exports.blockUser",
    "exports.unblockUser",
    "exports.uploadLoanPhoto",
    "exports.getLoanDisputes",
    "exports.createDispute",
    "exports.adminVerifyStudentId",
    "exports.adminSetUserBan",
    "exports.adminGetDisputes",
    "exports.adminResolveDispute",
    "exports.adminGetReports",
    "exports.getWanted",
    "exports.createWanted",
    "exports.updateWanted",
    "exports.deleteWanted",
    "exports.streamChatMessages",
  ]) {
    assert.ok(ctrlSrc.includes(fn), `Expected controller export ${fn}`);
  }
  const wantedSrc = fs.readFileSync(
    path.join(__dirname, "../src/routes/wanted.routes.js"),
    "utf8",
  );
  assert.ok(wantedSrc.includes("feat.getWanted") && wantedSrc.includes("feat.createWanted"));
});

test("D1 and Postgres schemas define MVP and growth tables & columns", () => {
  const schema = fs.readFileSync(path.join(__dirname, "../schema.sql"), "utf8");
  const pgMig = fs.readFileSync(
    path.join(__dirname, "../migrations/add_mvp_growth_features.sql"),
    "utf8",
  );
  for (const sym of [
    "student_id_status",
    "overdue_strikes",
    "is_banned",
    "min_borrower_rating",
    "pickup_zone",
    "is_exam_essential",
    "is_featured",
    "handover_photo_url",
    "return_photo_url",
    "late_days",
    "late_fee",
    "deposit_forfeited",
    "disputes",
    "user_reports",
    "blocked_users",
    "wanted_requests",
  ]) {
    assert.ok(schema.includes(sym), `schema.sql missing ${sym}`);
    assert.ok(pgMig.includes(sym), `PG migration missing ${sym}`);
  }
});

test("Cloudflare Worker responds on /api/health and contains new routes", async () => {
  const workerPath = path.join(__dirname, "../src/worker.js");
  const workerSrc = fs.readFileSync(workerPath, "utf8");
  for (const route of [
    "/api/users/me/student-id",
    "/api/users/me/blocked",
    "/api/wanted",
    "/api/admin/disputes",
    "/api/admin/reports",
    "text/event-stream",
    "markOverdueLoans",
    "ensureLoanHandoverCode",
    "l.handover_code",
  ]) {
    assert.ok(workerSrc.includes(route), `worker.js missing ${route}`);
  }

  const mod = await import("file://" + workerPath.replace(/\\/g, "/"));
  const res = await mod.default.fetch(
    new Request("https://example.test/api/health", { method: "GET" }),
    { DB: null },
  );
  assert.equal(res.status, 200);
  const json = await res.json();
  assert.equal(json.ok, true);
});
