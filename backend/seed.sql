INSERT INTO users (full_name, email, password, role) VALUES
('Admin','admin@patancollege.edu.np','ef92b778bafe771e89245b89ecbc08a44a4e166c06659911881f383d4473e94f','admin'),
('Nabin Dhakal','nabin.dhakal@patancollege.edu.np','ef92b778bafe771e89245b89ecbc08a44a4e166c06659911881f383d4473e94f','user'),
('Melan Parajuli','melan@patancollege.edu.np','ef92b778bafe771e89245b89ecbc08a44a4e166c06659911881f383d4473e94f','user'),
('Sulabh Shah','sulabh@patancollege.edu.np','ef92b778bafe771e89245b89ecbc08a44a4e166c06659911881f383d4473e94f','user'),
('Arun Shrestha','arun@patancollege.edu.np','ef92b778bafe771e89245b89ecbc08a44a4e166c06659911881f383d4473e94f','user');

INSERT INTO items (title, description, category, condition, owner_id, is_available, item_value, deposit_amount, per_day_charge) VALUES
('Scientific Calculator','Casio fx-991EX','Electronics','Good',2,1,2500,500,50),
('Engineering Drawing Set','Complete set','Stationery','Good',3,1,1500,300,30),
('Lab Coat','White medium','Clothing','Good',4,1,800,200,20),
('Power Bank 10000mAh','Fast charge','Electronics','Good',5,1,2000,400,40),
('Campus Bicycle','Gear bike','Vehicle','Fair',2,1,8000,1000,100);
