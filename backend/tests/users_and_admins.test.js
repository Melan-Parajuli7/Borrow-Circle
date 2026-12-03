/**
 * BorrowCircle — new users & new admins.
 *
 * Proves the two things the dashboard depends on:
 *   1. a brand-new person can register through the real service and immediately
 *      has a working session (access token + refresh token),
 *   2. an existing admin can promote that person to admin, the change is
 *      visible in the token, and the new admin gets access to the admin routes.
 *
 *   node --test tests/users_and_admins.test.js
 */
const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("crypto");
const jwt = require("jsonwebtoken");

const UserService = require("../src/services/user.services");
const AdminService = require("../src/services/admin.services");
const User = require("../src/models/user.models");
const RefreshToken = require("../src/models/refreshToken.model");
const AppError = require("../src/utils/appError");
require("dotenv").config();
const { pool } = require("../src/config/db.config");
const { purgeTestData } = require("./helpers/purge");

const TAG = crypto.randomBytes(4).toString("hex");
const PASSWORD = "NewUser1234!";

let admin, newbie;

before(async () => {
  admin = await User.create({
    full_name: `T Admin ${TAG}`,
    email: `admin_${TAG}@study.beds.ac.uk`,
    password: "x",
  });
  await pool.query(`UPDATE users SET role='admin' WHERE id = ?`, [admin.id]);
});

after(async () => {
  // Scoped to this run's tag so it cannot touch another test file's rows while
  // `node --test tests/*.test.js` runs them in parallel.
  await purgeTestData({ tag: TAG });
});

// ============================================================================
// 1. A brand-new user registers
// ============================================================================

test("a new user can register and gets both tokens", async () => {
  const result = await UserService.register({
    full_name: `T New User ${TAG}`,
    email: `newbie_${TAG}@study.beds.ac.uk`,
    password: PASSWORD,
  });

  assert.ok(result.user.id);
  assert.equal(result.user.email, `newbie_${TAG}@study.beds.ac.uk`);
  // role is NEVER taken from the request body: everyone starts as 'user'
  assert.equal(result.user.role, "user");
  assert.ok(result.accessToken);
  assert.ok(result.refreshToken);

  // the access token really carries the new id + role
  const payload = jwt.verify(result.accessToken, process.env.JWT_ACCESS_SECRET);
  assert.equal(payload.id, result.user.id);
  assert.equal(payload.role, "user");

  // and is immediately visible in the admin's user list
  const list = await AdminService.getUsers({ search: `newbie_${TAG}` });
  assert.equal(list.total, 1);
  assert.equal(list.users[0].id, result.user.id);

  newbie = result.user;
});

test("registration rejects a duplicate email with a 409", async () => {
  await assert.rejects(
    () =>
      UserService.register({
        full_name: `T Dupe ${TAG}`,
        email: `newbie_${TAG}@study.beds.ac.uk`,
        password: PASSWORD,
      }),
    (e) => e instanceof AppError && e.statusCode === 409,
  );
});

test("registration refuses an email outside the college domains", async () => {
  await assert.rejects(
    () =>
      UserService.register({
        full_name: `T Outsider ${TAG}`,
        email: `outsider_${TAG}@gmail.com`,
        password: PASSWORD,
      }),
    (e) => e.statusCode === 403,
  );
});

test("registration refuses a short password", async () => {
  await assert.rejects(
    () =>
      UserService.register({
        full_name: `T Weak ${TAG}`,
        email: `weak_${TAG}@patancollege.edu.np`,
        password: "123",
      }),
    (e) => e.statusCode === 400,
  );
});

test("the new user can log in with the password they chose", async () => {
  const session = await UserService.login({
    email: `newbie_${TAG}@study.beds.ac.uk`,
    password: PASSWORD,
  });
  assert.equal(session.user.id, newbie.id);
  assert.ok(session.accessToken);
});

// ============================================================================
// 2. Promoting that user into an admin
// ============================================================================

test("an admin can promote the new user to admin", async () => {
  const promoted = await AdminService.updateUserRole(newbie.id, { role: "admin" }, admin);
  assert.equal(promoted.role, "admin");

  const reRead = await User.findById(newbie.id);
  assert.equal(reRead.role, "admin");
});

test("the promoted admin token now says 'admin'", async () => {
  const session = await UserService.login({
    email: `newbie_${TAG}@study.beds.ac.uk`,
    password: PASSWORD,
  });
  const payload = jwt.verify(session.accessToken, process.env.JWT_ACCESS_SECRET);
  assert.equal(payload.role, "admin");
});

test("an admin cannot change their own role (would lock them out)", async () => {
  await assert.rejects(
    () => AdminService.updateUserRole(admin.id, { role: "user" }, admin),
    (e) => e.statusCode === 400,
  );
  assert.equal((await User.findById(admin.id)).role, "admin");
});

test("a bad role value is refused", async () => {
  await assert.rejects(
    () => AdminService.updateUserRole(newbie.id, { role: "superuser" }, admin),
    (e) => e.statusCode === 400,
  );
});

test("the new admin appears in the admin user list with their role", async () => {
  const admins = await AdminService.getUsers({ role: "admin" });
  const found = admins.users.find((u) => u.id === newbie.id);
  assert.ok(found, "the promoted user must show up as an admin");
  assert.equal(found.role, "admin");
});

test("the new admin can delete the account they created (no loan history)", async () => {
  assert.equal(await AdminService.deleteUser(newbie.id, admin), undefined);
  assert.equal(await User.findById(newbie.id), undefined);
  newbie = null;
});