const { pool } = require("../config/db.config");
const AppError = require("../utils/appError");

const DISPUTE_REASONS = ["item_damaged", "not_returned", "missing_parts", "other"];
const DISPUTE_RESOLUTIONS = ["refund_deposit", "forfeit_deposit", "partial_refund", "dismissed"];
const STUDENT_ID_STATUSES = ["unverified", "pending", "verified", "rejected"];
const WANTED_STATUSES = ["open", "fulfilled", "closed"];

const parseId = (v, label = "id") => {
  const n = Number(v);
  if (!Number.isInteger(n) || n <= 0) throw new AppError(`Invalid ${label}`, 400);
  return n;
};

exports.uploadStudentId = async (req, res, next) => {
  try {
    const idUrl = req.file ? `/uploads/student_ids/${req.file.filename}` : req.body.student_id_url;
    if (!idUrl) throw new AppError("Student ID image is required", 400);
    const { rows } = await pool.query(
      `UPDATE users SET student_id_url = $1, student_id_status = 'pending', updated_at = NOW()
        WHERE id = $2
        RETURNING id, full_name, email, role, avatar, student_id_url, student_id_status, overdue_strikes, is_banned, ban_reason, created_at, updated_at`,
      [idUrl, req.user.id],
    );
    res.json({ success: true, user: rows[0] });
  } catch (err) { next(err); }
};

exports.getBlockedUsers = async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT bu.blocked_id AS id, u.full_name, u.avatar, bu.created_at
         FROM blocked_users bu JOIN users u ON u.id = bu.blocked_id
        WHERE bu.blocker_id = $1 ORDER BY bu.created_at DESC`,
      [req.user.id],
    );
    res.json({ success: true, blocked: rows });
  } catch (err) { next(err); }
};

exports.getUserTrust = async (req, res, next) => {
  try {
    const targetId = parseId(req.params.id, "user id");
    const { rows: uRows } = await pool.query(
      `SELECT id, full_name, email, COALESCE(student_id_status, 'unverified') AS student_id_status,
              COALESCE(overdue_strikes, 0) AS overdue_strikes, COALESCE(is_banned, FALSE) AS is_banned
         FROM users WHERE id = $1`,
      [targetId],
    );
    if (!uRows[0]) throw new AppError("User not found", 404);
    const user = uRows[0];
    const { rows: revRows } = await pool.query(
      "SELECT COUNT(*)::int AS review_count, COALESCE(ROUND(AVG(rating)::numeric, 2), 0)::float8 AS avg_rating FROM reviews WHERE reviewee_id = $1",
      [targetId],
    );
    const { rows: loanRows } = await pool.query(
      `SELECT COUNT(*)::int AS completed_loans,
              COALESCE(SUM(CASE WHEN COALESCE(late_days, 0) = 0 AND status = 'returned' THEN 1 ELSE 0 END), 0)::int AS on_time_returns
         FROM loans WHERE borrower_id = $1 AND returned_at IS NOT NULL`,
      [targetId],
    );
    const completed = loanRows[0].completed_loans;
    const onTime = loanRows[0].on_time_returns;
    const onTimeRate = completed > 0 ? Math.round((onTime / completed) * 100) : 100;
    const avgRating = revRows[0].avg_rating;
    const reviewCount = revRows[0].review_count;
    const verifiedBonus = user.student_id_status === "verified" ? 15 : 5;
    const ratingScore = reviewCount > 0 ? (avgRating / 5) * 45 : 32;
    const returnScore = (onTimeRate / 100) * 40;
    const trustScore = Math.max(0, Math.min(100, Math.round(verifiedBonus + ratingScore + returnScore - user.overdue_strikes * 15)));
    res.json({
      success: true,
      trust: {
        user_id: user.id,
        full_name: user.full_name,
        student_id_status: user.student_id_status,
        verified_email: Boolean(user.email),
        overdue_strikes: user.overdue_strikes,
        is_banned: user.is_banned,
        completed_loans: completed,
        on_time_returns: onTime,
        on_time_rate: onTimeRate,
        avg_rating: avgRating,
        review_count: reviewCount,
        trust_score: trustScore,
      },
    });
  } catch (err) { next(err); }
};

exports.reportUser = async (req, res, next) => {
  try {
    const targetId = parseId(req.params.id, "user id");
    if (targetId === req.user.id) throw new AppError("You cannot report yourself", 400);
    const reason = String(req.body.reason || "safety_concern").trim();
    const details = req.body.details ? String(req.body.details).trim() : null;
    const { rows } = await pool.query(
      "INSERT INTO user_reports (reporter_id, reported_user_id, reason, details) VALUES ($1, $2, $3, $4) RETURNING *",
      [req.user.id, targetId, reason, details],
    );
    res.status(201).json({ success: true, report: rows[0] });
  } catch (err) { next(err); }
};

exports.blockUser = async (req, res, next) => {
  try {
    const targetId = parseId(req.params.id, "user id");
    if (targetId === req.user.id) throw new AppError("You cannot block yourself", 400);
    await pool.query(
      "INSERT INTO blocked_users (blocker_id, blocked_id) VALUES ($1, $2) ON CONFLICT DO NOTHING",
      [req.user.id, targetId],
    );
    res.json({ success: true, blocked: true });
  } catch (err) { next(err); }
};

exports.unblockUser = async (req, res, next) => {
  try {
    const targetId = parseId(req.params.id, "user id");
    await pool.query("DELETE FROM blocked_users WHERE blocker_id = $1 AND blocked_id = $2", [req.user.id, targetId]);
    res.json({ success: true, blocked: false });
  } catch (err) { next(err); }
};

exports.uploadLoanPhoto = (col) => async (req, res, next) => {
  try {
    const loanId = parseId(req.params.id, "loan id");
    const { rows: lRows } = await pool.query("SELECT * FROM loans WHERE id = $1", [loanId]);
    if (!lRows[0]) throw new AppError("Loan not found", 404);
    if (lRows[0].borrower_id !== req.user.id && lRows[0].owner_id !== req.user.id) {
      throw new AppError("Not allowed on this loan", 403);
    }
    const photoUrl = req.file ? `/uploads/loan_evidence/${req.file.filename}` : req.body.photo_url;
    if (!photoUrl) throw new AppError("Photo file is required", 400);
    await pool.query(`UPDATE loans SET ${col} = $1, updated_at = NOW() WHERE id = $2`, [photoUrl, loanId]);
    res.json({ success: true, photo_url: photoUrl });
  } catch (err) { next(err); }
};

exports.getLoanDisputes = async (req, res, next) => {
  try {
    const loanId = parseId(req.params.id, "loan id");
    const { rows } = await pool.query(
      `SELECT d.*, u.full_name AS reporter_name
         FROM disputes d JOIN users u ON u.id = d.reporter_id
        WHERE d.loan_id = $1 ORDER BY d.created_at DESC`,
      [loanId],
    );
    res.json({ success: true, disputes: rows });
  } catch (err) { next(err); }
};

exports.createDispute = async (req, res, next) => {
  try {
    const loanId = parseId(req.params.id, "loan id");
    const { rows: lRows } = await pool.query("SELECT * FROM loans WHERE id = $1", [loanId]);
    if (!lRows[0]) throw new AppError("Loan not found", 404);
    if (lRows[0].borrower_id !== req.user.id && lRows[0].owner_id !== req.user.id) {
      throw new AppError("Only loan participants can file a dispute", 403);
    }
    const reason = String(req.body.reason || "item_damaged").toLowerCase();
    if (!DISPUTE_REASONS.includes(reason)) throw new AppError("Invalid dispute reason", 400);
    const description = req.body.description ? String(req.body.description).trim() : null;
    const evidenceUrl = req.file ? `/uploads/loan_evidence/${req.file.filename}` : (req.body.evidence_photo_url || null);
    const { rows } = await pool.query(
      `INSERT INTO disputes (loan_id, reporter_id, reason, description, evidence_photo_url)
       VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      [loanId, req.user.id, reason, description, evidenceUrl],
    );
    res.status(201).json({ success: true, dispute: rows[0] });
  } catch (err) { next(err); }
};

exports.adminVerifyStudentId = async (req, res, next) => {
  try {
    const userId = parseId(req.params.id, "user id");
    const status = String(req.body.status || "");
    if (!STUDENT_ID_STATUSES.includes(status)) throw new AppError("Invalid Student ID status", 400);
    const { rows } = await pool.query(
      "UPDATE users SET student_id_status = $1, updated_at = NOW() WHERE id = $2 RETURNING *",
      [status, userId],
    );
    if (!rows[0]) throw new AppError("User not found", 404);
    res.json({ success: true, user: rows[0] });
  } catch (err) { next(err); }
};

exports.adminSetUserBan = async (req, res, next) => {
  try {
    const userId = parseId(req.params.id, "user id");
    const isBanned = Boolean(req.body.is_banned);
    const reason = isBanned ? (req.body.ban_reason || "Policy violation") : null;
    const { rows } = await pool.query(
      "UPDATE users SET is_banned = $1, ban_reason = $2, updated_at = NOW() WHERE id = $3 RETURNING *",
      [isBanned, reason, userId],
    );
    if (!rows[0]) throw new AppError("User not found", 404);
    res.json({ success: true, user: rows[0] });
  } catch (err) { next(err); }
};

exports.adminGetDisputes = async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT d.*, l.item_id, l.deposit_amount, l.handover_photo_url, l.return_photo_url,
              i.title AS item_title, rep.full_name AS reporter_name
         FROM disputes d
         JOIN loans l ON l.id = d.loan_id
         JOIN items i ON i.id = l.item_id
         JOIN users rep ON rep.id = d.reporter_id
        ORDER BY d.created_at DESC`,
    );
    res.json({ success: true, disputes: rows, total: rows.length, page: 1, limit: 50, totalPages: 1 });
  } catch (err) { next(err); }
};

exports.adminResolveDispute = async (req, res, next) => {
  try {
    const disputeId = parseId(req.params.id, "dispute id");
    const resolution = String(req.body.resolution || "");
    if (!DISPUTE_RESOLUTIONS.includes(resolution)) throw new AppError("Invalid resolution", 400);
    const { rows } = await pool.query(
      `UPDATE disputes SET status = 'resolved', resolution = $1, admin_notes = $2, resolved_by = $3, updated_at = NOW()
        WHERE id = $4 RETURNING *`,
      [resolution, req.body.admin_notes || null, req.user.id, disputeId],
    );
    if (!rows[0]) throw new AppError("Dispute not found", 404);
    res.json({ success: true, dispute: rows[0] });
  } catch (err) { next(err); }
};

exports.adminGetReports = async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT ur.*, rep.full_name AS reporter_name, tgt.full_name AS reported_user_name
         FROM user_reports ur
         JOIN users rep ON rep.id = ur.reporter_id
         JOIN users tgt ON tgt.id = ur.reported_user_id
        ORDER BY ur.created_at DESC`,
    );
    res.json({ success: true, reports: rows, total: rows.length });
  } catch (err) { next(err); }
};

exports.getWanted = async (req, res, next) => {
  try {
    const { rows } = await pool.query(
      `SELECT w.*, u.full_name AS requester_name, u.avatar AS requester_avatar,
              COALESCE(u.student_id_status, 'unverified') AS requester_student_id_status
         FROM wanted_requests w JOIN users u ON u.id = w.requester_id
        WHERE w.status = 'open'
        ORDER BY w.created_at DESC LIMIT 50`,
    );
    res.json({ success: true, wanted: rows, total: rows.length, page: 1, limit: 50, totalPages: 1, has_more: false });
  } catch (err) { next(err); }
};

exports.createWanted = async (req, res, next) => {
  try {
    const title = String(req.body.title || "").trim();
    if (!title) throw new AppError("Title is required", 400);
    const { rows } = await pool.query(
      `INSERT INTO wanted_requests (requester_id, title, category, notes, needed_from, needed_to)
       VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      [req.user.id, title, req.body.category || null, req.body.notes || null, req.body.needed_from || null, req.body.needed_to || null],
    );
    res.status(201).json({ success: true, wanted: rows[0] });
  } catch (err) { next(err); }
};

exports.updateWanted = async (req, res, next) => {
  try {
    const id = parseId(req.params.id, "wanted id");
    const status = String(req.body.status || "fulfilled");
    if (!WANTED_STATUSES.includes(status)) throw new AppError("Invalid status", 400);
    const { rows } = await pool.query("UPDATE wanted_requests SET status = $1 WHERE id = $2 AND requester_id = $3 RETURNING *", [status, id, req.user.id]);
    if (!rows[0]) throw new AppError("Wanted request not found", 404);
    res.json({ success: true, wanted: rows[0] });
  } catch (err) { next(err); }
};

exports.deleteWanted = async (req, res, next) => {
  try {
    const id = parseId(req.params.id, "wanted id");
    await pool.query("DELETE FROM wanted_requests WHERE id = $1 AND requester_id = $2", [id, req.user.id]);
    res.json({ success: true });
  } catch (err) { next(err); }
};

exports.streamChatMessages = async (req, res, next) => {
  try {
    const convId = parseId(req.params.id, "conversation id");
    let lastId = Number(req.query.after_id || 0);
    res.setHeader("Content-Type", "text/event-stream");
    res.setHeader("Cache-Control", "no-cache");
    res.setHeader("Connection", "keep-alive");
    res.write("retry: 2000\n\n");

    let closed = false;
    req.on("close", () => { closed = true; });

    const push = async () => {
      if (closed) return;
      const { rows } = await pool.query(
        `SELECT m.id, m.conversation_id, m.sender_id, m.text, m.is_read, m.created_at,
                u.full_name AS sender_name, u.avatar AS sender_avatar
           FROM messages m JOIN users u ON u.id = m.sender_id
          WHERE m.conversation_id = $1 AND m.id > $2
          ORDER BY m.id ASC LIMIT 50`,
        [convId, lastId],
      );
      if (rows.length > 0) {
        lastId = rows[rows.length - 1].id;
        res.write(`event: messages\ndata: ${JSON.stringify(rows)}\n\n`);
      } else {
        res.write(": keep-alive\n\n");
      }
    };

    await push();
    const timer = setInterval(() => {
      if (closed) { clearInterval(timer); return; }
      push().catch(() => {});
    }, 1500);
    setTimeout(() => {
      clearInterval(timer);
      if (!closed) res.end();
    }, 25000);
  } catch (err) { next(err); }
};
