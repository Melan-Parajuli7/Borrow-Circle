INSERT INTO borrow_requests (item_id, requester_id, start_date, end_date, message, status) VALUES
(1,3,'2026-12-05','2026-12-10','Need calculator for exam','approved'),
(2,5,'2026-12-06','2026-12-09','Need drawing set','pending');

INSERT INTO loans (request_id,item_id,borrower_id,owner_id,start_date,end_date,status) VALUES
(1,1,3,2,'2026-12-05','2026-12-10','active');

INSERT INTO conversations (participant1_id,participant2_id,item_id,loan_id,type) VALUES
(2,3,1,1,'loan');

INSERT INTO messages (conversation_id,sender_id,text,is_read) VALUES
(1,3,'Hi, when can I collect the calculator?',0),
(1,2,'Tomorrow morning works.',1);

INSERT INTO reviews (loan_id,reviewer_id,reviewee_id,rating,comment) VALUES
(1,3,2,5,'Great lender, item in good condition.');

INSERT INTO refresh_tokens (user_id,token,expires_at,revoked) VALUES
(2,'sample-refresh-token',datetime('now','+7 days'),0);
