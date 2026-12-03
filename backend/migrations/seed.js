// ============================================================================
// BorrowCircle - SQLite seed data (idempotent, deterministic).
// Creates 4 users, 4-5 items, finished + pending borrows, reviews and chats.
// Password for every account is "Password123" (bcrypt-hashed).
// Run with:  node migrations/run.js
// ============================================================================
const path = require("path");
const bcrypt = require("bcryptjs");
const { db, DB_PATH } = require("../src/config/db.config");

const PASSWORD = "Password123";

const seed = async () => {
  const existing = db.prepare("SELECT COUNT(*) AS n FROM users").get().n;
  if (existing > 0) {
    console.log(`Seed skipped: ${existing} users already present.`);
    return;
  }

  const hash = await bcrypt.hash(PASSWORD, 10);
  const now = new Date().toISOString();

  const insertUser = db.prepare(
    `INSERT INTO users (full_name, email, password, role, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?)`,
  );
  const insertItem = db.prepare(
    `INSERT INTO items
       (title, description, category, condition, image_url, is_group_item, group_name,
        is_available, owner_id, item_value, deposit_amount, per_day_charge,
        insurance_amount, insurance_type, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  );
  const insertRequest = db.prepare(
    `INSERT INTO borrow_requests (item_id, requester_id, start_date, end_date, status, message, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
  );
  const insertLoan = db.prepare(
    `INSERT INTO loans
       (request_id, item_id, borrower_id, owner_id, start_date, end_date, status,
        handover_code, handed_over_at, returned_at, deposit_amount, insurance_amount,
        deposit_paid, insurance_paid, deposit_refunded, deposit_paid_at, insurance_paid_at,
        deposit_refunded_at, deposit_method, insurance_method, deposit_reference,
        insurance_reference, refund_reference, per_day_charge, rental_days, rental_total,
        rental_paid, rental_paid_at, rental_method, rental_reference, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  );
  const insertReview = db.prepare(
    `INSERT INTO reviews (loan_id, reviewer_id, reviewee_id, rating, comment, created_at)
     VALUES (?, ?, ?, ?, ?, ?)`,
  );
  const insertConversation = db.prepare(
    `INSERT INTO conversations (loan_id, item_id, participant1_id, participant2_id, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?)`,
  );
  const insertMessage = db.prepare(
    `INSERT INTO messages (conversation_id, sender_id, text, is_read, created_at)
     VALUES (?, ?, ?, ?, ?)`,
  );

  const tx = db.transaction(() => {
    // ---- users ----
    const adminId = insertUser.run("Admin", "admin@patancollege.edu.np", hash, "admin", now, now).lastInsertRowid;
    const milanId = insertUser.run("Milan", "milan@patancollege.edu.np", hash, "user", now, now).lastInsertRowid;
    const sulabhId = insertUser.run("Sulabh", "sulabh@patancollege.edu.np", hash, "user", now, now).lastInsertRowid;
    const nabinId = insertUser.run("Nabin", "nabin@patancollege.edu.np", hash, "user", now, now).lastInsertRowid;

    // ---- items ----
    const cameraId = insertItem.run(
      "Canon DSLR Camera", "A good DSLR for events and trips.", "electronics", "good",
      null, 0, null, 1, milanId, 60000, 5000, 800, 200, "per_week", now, now,
    ).lastInsertRowid;
    const projectorId = insertItem.run(
      "Epson Projector", "1080p projector for presentations.", "electronics", "like_new",
      null, 0, null, 1, sulabhId, 45000, 4000, 500, 150, "per_loan", now, now,
    ).lastInsertRowid;
    const drillId = insertItem.run(
      "Cordless Drill Kit", "Battery drill with bits.", "tools", "new",
      null, 0, null, 1, nabinId, 12000, 1000, 200, 50, "per_day", now, now,
    ).lastInsertRowid;
    const tentId = insertItem.run(
      "Camping Tent (4P)", "Waterproof 4-person tent.", "outdoor", "good",
      null, 1, "Adventure Club", 1, milanId, 15000, 1500, 300, 80, "per_day", now, now,
    ).lastInsertRowid;
    const speakerId = insertItem.run(
      "JBL Party Speaker", "Loud bluetooth speaker.", "electronics", "fair",
      null, 0, null, 0, sulabhId, 20000, 2000, 400, 100, "per_loan", now, now,
    ).lastInsertRowid;

    // ---- finished borrow #1: camera (milan owns, nabin borrows) ----
    const req1 = insertRequest.run(cameraId, nabinId, "2026-10-01", "2026-10-04", "approved", "For a short trip", now, now).lastInsertRowid;
    const loan1 = insertLoan.run(
      req1, cameraId, nabinId, milanId, "2026-10-01", "2026-10-04", "returned",
      "123456", "2026-10-01T09:00:00Z", "2026-10-04T18:00:00Z",
      5000, 200, 1, 1, 1, "2026-10-01T09:00:00Z", "2026-10-01T09:05:00Z",
      "2026-10-04T18:10:00Z", "wallet", "card", "DEP-1", "INS-1", "REF-1",
      800, 4, 3200, 1, "2026-10-01T09:10:00Z", "wallet", "RENT-1", now, now,
    ).lastInsertRowid;
    insertReview.run(loan1, nabinId, milanId, 5, "Great camera, smooth handover.", now);
    insertReview.run(loan1, milanId, nabinId, 5, "Returned on time, thanks!", now);

    // ---- finished borrow #2: projector (sulabh owns, milan borrows) ----
    const req2 = insertRequest.run(projectorId, milanId, "2026-09-10", "2026-09-12", "approved", "Office presentation", now, now).lastInsertRowid;
    const loan2 = insertLoan.run(
      req2, projectorId, milanId, sulabhId, "2026-09-10", "2026-09-12", "returned",
      "654321", "2026-09-10T10:00:00Z", "2026-09-12T17:00:00Z",
      4000, 150, 1, 1, 1, "2026-09-10T10:00:00Z", "2026-09-10T10:05:00Z",
      "2026-09-12T17:10:00Z", "card", "wallet", "DEP-2", "INS-2", "REF-2",
      500, 3, 1500, 1, "2026-09-10T10:10:00Z", "card", "RENT-2", now, now,
    ).lastInsertRowid;
    insertReview.run(loan2, milanId, sulabhId, 4, "Good projector, a bit dim.", now);

    // ---- pending borrow request: drill (nabin owns, sulabh requests) ----
    insertRequest.run(drillId, sulabhId, "2026-12-10", "2026-12-12", "pending", "Need it for the weekend", now, now);

    // ---- active loan: tent (milan owns, sulabh borrows) ----
    const req4 = insertRequest.run(tentId, sulabhId, "2026-12-01", "2026-12-05", "approved", "Camping trip", now, now).lastInsertRowid;
    insertLoan.run(
      req4, tentId, sulabhId, milanId, "2026-12-01", "2026-12-05", "active",
      "112233", "2026-12-01T08:00:00Z", null,
      1500, 80, 1, 1, 0, "2026-12-01T08:00:00Z", "2026-12-01T08:05:00Z",
      null, "wallet", "wallet", "DEP-4", "INS-4", null,
      300, 5, 1500, 1, "2026-12-01T08:10:00Z", "wallet", "RENT-4", now, now,
    );

    // ---- chat: finished loan #1 thread (lender milan <-> borrower nabin) ----
    const conv1 = insertConversation.run(loan1, null, milanId, nabinId, now, now).lastInsertRowid;
    insertMessage.run(conv1, milanId, "Hi, the camera is ready for pickup.", 1, "2026-10-01T08:30:00Z");
    insertMessage.run(conv1, nabinId, "Thanks, on my way.", 1, "2026-10-01T08:45:00Z");
    insertMessage.run(conv1, milanId, "Here is the handover code: 123456.", 1, "2026-10-01T08:55:00Z");
    insertMessage.run(conv1, nabinId, "Got it, see you soon.", 1, "2026-10-01T08:58:00Z");

    // ---- chat: admin support thread (user nabin <-> admin) ----
    const conv2 = insertConversation.run(null, null, adminId, nabinId, now, now).lastInsertRowid;
    insertMessage.run(conv2, nabinId, "Hi, how do I list an item?", 0, "2026-11-20T10:00:00Z");
  });

  tx();
  console.log(`Seed complete: 4 users, 5 items, 2 finished + 1 pending + 1 active borrow, chats.`);
  console.log(`DB: ${DB_PATH}`);
};

seed()
  .then(() => db.close())
  .catch((err) => {
    console.error("Seed failed:", err.message);
    process.exitCode = 1;
    db.close();
  });