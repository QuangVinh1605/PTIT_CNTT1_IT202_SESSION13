drop database ss_13;
create database ss_13;
use ss_13;

-- 1. tạo bảng users
create table users (
    user_id int primary key auto_increment,
    username varchar(50) unique not null,
    email varchar(100) unique not null,
    created_at date,
    follower_count int default 0,
    post_count int default 0
);

-- tạo bảng posts
create table posts (
    post_id int primary key auto_increment,
    user_id int,
    content text,
    created_at datetime,
    like_count int default 0,
    foreign key (user_id) references users(user_id) on delete cascade
);

-- 2. thêm dữ liệu mẫu vào bảng users
insert into users (username, email, created_at) values
('alice', 'alice@example.com', '2025-01-01'),
('bob', 'bob@example.com', '2025-01-02'),
('charlie', 'charlie@example.com', '2025-01-03');


-- bai 1:
delimiter //

-- trigger tăng post_count khi thêm bài viết
create trigger after_post_insert
after insert on posts
for each row
begin
    update users 
    set post_count = post_count + 1
    where user_id = new.user_id;
end //

-- trigger giảm post_count khi xóa bài viết
create trigger after_post_delete
after delete on posts
for each row
begin
    update users 
    set post_count = post_count - 1
    where user_id = old.user_id;
end //

delimiter ;

insert into posts (user_id, content, created_at) values
(1, 'hello world from alice!', '2025-01-10 10:00:00'),
(1, 'second post by alice', '2025-01-10 12:00:00'),
(2, 'bob first post', '2025-01-11 09:00:00'),
(3, 'charlie sharing thoughts', '2025-01-12 15:00:00');

-- kiểm tra kết quả
select user_id, username, post_count from users;


-- xóa bài đăng bất kỳ
delete from posts where post_id = 2;

-- kiểm tra lại
select user_id, username, post_count from users;


-- bai2: 
-- 1. tạo bảng likes
create table likes (
    like_id int primary key auto_increment,
    user_id int,
    post_id int,
    liked_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id) on delete cascade,
    foreign key (post_id) references posts(post_id) on delete cascade
);

-- 2. thêm dữ liệu mẫu (dựa trên dữ liệu bài trước)
insert into likes (user_id, post_id, liked_at) values
(2, 1, '2025-01-10 11:00:00'),
(3, 1, '2025-01-10 13:00:00'),
(1, 3, '2025-01-11 10:00:00'),
(3, 4, '2025-01-12 16:00:00');

delimiter //

-- trigger tăng like_count khi có người thích bài viết
create trigger after_like_insert
after insert on likes
for each row
begin
    update posts 
    set like_count = like_count + 1
    where post_id = new.post_id;
end //

-- trigger giảm like_count khi người dùng bỏ thích (xóa dòng)
create trigger after_like_delete
after delete on likes
for each row
begin
    update posts 
    set like_count = like_count - 1
    where post_id = old.post_id;
end //

delimiter ;

create view user_statistics as
select 
    u.user_id, 
    u.username, 
    u.post_count, 
    sum(ifnull(p.like_count, 0)) as total_likes
from users u
left join posts p on u.user_id = p.user_id
group by u.user_id, u.username, u.post_count;

-- thêm một lượt thích mới của user 2 cho post 4
insert into likes (user_id, post_id, liked_at) values (2, 4, now());

-- kiểm tra cột like_count của bài đăng số 4
select post_id, content, like_count from posts where post_id = 4;

-- kiểm tra bảng thống kê qua view
select * from user_statistics;

-- bai3:
delimiter //

create trigger before_like_insert
before insert on likes
for each row
begin
    declare v_post_owner_id int;

    -- lấy user_id của người tạo ra bài viết
    select user_id into v_post_owner_id 
    from posts 
    where post_id = new.post_id;

    -- nếu người like trùng với người tạo bài viết thì báo lỗi
    if new.user_id = v_post_owner_id then
        signal sqlstate '45000' 
        set message_text = 'lỗi: bạn không thể tự like bài viết của chính mình!';
    end if;
end //

delimiter ;

delimiter //

create trigger after_like_update
after update on likes
for each row
begin
    -- nếu thay đổi bài viết được like
    if old.post_id <> new.post_id then
        -- giảm like ở bài viết cũ
        update posts 
        set like_count = like_count - 1 
        where post_id = old.post_id;

        -- tăng like ở bài viết mới
        update posts 
        set like_count = like_count + 1 
        where post_id = new.post_id;
    end if;
end //

delimiter ;


-- bob (id=2) like bài của alice (id=1)
insert into likes (user_id, post_id, liked_at) values (2, 1, now());

-- xem số like của post 1
select post_id, content, like_count from posts where post_id = 1;

-- tìm like_id vừa tạo hoặc dùng điều kiện cụ thể
update likes 
set post_id = 3 
where user_id = 2 and post_id = 1;

-- post 1 giảm 1 like, post 3 tăng 1 like
select post_id, content, like_count from posts where post_id in (1, 3);

-- xem bảng thống kê toàn diện
select * from user_statistics;

 -- bai 4:
 -- 1. tạo bảng post_history
create table post_history (
    history_id int primary key auto_increment,
    post_id int,
    old_content text,
    new_content text,
    changed_at datetime,
    changed_by_user_id int,
    foreign key (post_id) references posts(post_id) on delete cascade
);

delimiter //

create trigger before_post_update
before update on posts
for each row
begin
    -- chỉ ghi log nếu nội dung (content) thực sự thay đổi
    if old.content <> new.content then
        insert into post_history (
            post_id, 
            old_content, 
            new_content, 
            changed_at, 
            changed_by_user_id
        ) values (
            old.post_id, 
            old.content, 
            new.content, 
            now(), 
            old.user_id -- giả sử người sửa là chủ bài viết
        );
    end if;
end //

delimiter ;

-- cập nhật nội dung bài viết số 1
update posts 
set content = 'đây là nội dung mới của alice sau khi đã sửa!' 
where post_id = 1;

-- cập nhật thêm một lần nữa cho bài viết số 1
update posts 
set content = 'alice lại sửa nội dung lần thứ hai.' 
where post_id = 1;

-- xem lại lịch sử chỉnh sửa bài viết
select * from post_history;

-- kiểm tra bài viết số 1 sau khi update content
-- like_count vẫn phải giữ nguyên giá trị cũ, không bị reset về 0
select post_id, content, like_count from posts where post_id = 1;

-- thử thêm một like mới vào bài viết đã sửa để xem trigger like_count vẫn chạy tốt không
insert into likes (user_id, post_id) values (3, 1);

-- kiểm tra lại số lượt thích
select post_id, like_count from posts where post_id = 1;

-- xem lại view thống kê từ bài 2
select * from user_statistics;

-- bai5:
delimiter //

create procedure add_user(
    p_username varchar(50), 
    p_email varchar(100), 
    p_created_at date
)
begin
    insert into users (username, email, created_at) 
    values (p_username, p_email, p_created_at);
end //

delimiter ;

delimiter //

create trigger before_user_insert
before insert on users
for each row
begin
    -- 1. kiểm tra định dạng email (phải có ký tự '@' và '.')
    if new.email not like '%@%.%' then
        signal sqlstate '45000'
        set message_text = 'lỗi: định dạng email không hợp lệ (phải chứa @ và dấu chấm)!';
    end if;

    -- 2. kiểm tra username (chỉ cho phép chữ cái, số và dấu gạch dưới)
    -- sử dụng regexp (regular expression) để kiểm tra mẫu chuỗi
    if new.username not regexp '^[a-zA-z0-9_]+$' then
        signal sqlstate '45000'
        set message_text = 'lỗi: username không được chứa ký tự đặc biệt (chỉ dùng chữ, số, _)!';
    end if;
end //

delimiter ;

-- trường hợp 1: dữ liệu hoàn toàn hợp lệ
call add_user('nguyen_van_a', 'vanya@gmail.com', curdate());

-- trường hợp 2: lỗi email (thiếu dấu chấm)
-- kết quả: sẽ báo lỗi 'định dạng email không hợp lệ'
call add_user('user_test', 'test@gmailcom', curdate());

-- trường hợp 3: lỗi username (chứa dấu cách hoặc ký tự đặc biệt)
-- kết quả: sẽ báo lỗi 'username không được chứa ký tự đặc biệt'
call add_user('user 123!', 'user123@gmail.com', curdate());

-- chỉ những dữ liệu ở trường hợp 1 mới được xuất hiện ở đây
select * from users;

-- bai 6:
-- 1. tạo bảng friendships
create table friendships (
    follower_id int,
    followee_id int,
    status enum('pending', 'accepted') default 'accepted',
    primary key (follower_id, followee_id),
    foreign key (follower_id) references users(user_id) on delete cascade,
    foreign key (followee_id) references users(user_id) on delete cascade
);

delimiter //

-- trigger tăng follower_count khi có người theo dõi mới
create trigger after_friendship_insert
after insert on friendships
for each row
begin
    if new.status = 'accepted' then
        update users 
        set follower_count = follower_count + 1
        where user_id = new.followee_id;
    end if;
end //

-- trigger giảm follower_count khi hủy theo dõi
create trigger after_friendship_delete
after delete on friendships
for each row
begin
    if old.status = 'accepted' then
        update users 
        set follower_count = follower_count - 1
        where user_id = old.followee_id;
    end if;
end //

delimiter ;

delimiter //

create procedure follow_user(
    p_follower_id int, 
    p_followee_id int, 
    p_status enum('pending', 'accepted')
)
begin
    -- 1. kiểm tra tránh tự follow chính mình
    if p_follower_id = p_followee_id then
        signal sqlstate '45000'
        set message_text = 'lỗi: bạn không thể tự theo dõi chính mình!';
    end if;

    -- 2. sử dụng insert ignore hoặc check trùng để tránh lỗi khóa chính
    insert into friendships (follower_id, followee_id, status)
    values (p_follower_id, p_followee_id, p_status)
    on duplicate key update status = p_status; 
    -- nếu đã tồn tại thì cập nhật trạng thái thay vì báo lỗi
end //

delimiter ;

create view user_profile as
select 
    u.user_id, 
    u.username, 
    u.follower_count, 
    u.post_count, 
    sum(ifnull(p.like_count, 0)) as total_likes,
    (select content from posts where user_id = u.user_id order by created_at desc limit 1) as recent_post
from users u
left join posts p on u.user_id = p.user_id
group by u.user_id, u.username, u.follower_count, u.post_count;

-- alice (1) follow bob (2)
call follow_user(1, 2, 'accepted');

-- charlie (3) follow bob (2)
call follow_user(3, 2, 'accepted');

-- kiểm tra follower_count của bob (phải bằng 2)
select user_id, username, follower_count from users where user_id = 2;

-- lệnh này sẽ báo lỗi
call follow_user(1, 1, 'accepted');

-- alice hủy follow bob
delete from friendships where follower_id = 1 and followee_id = 2;

-- kiểm tra lại follower_count của bob (phải giảm xuống còn 1)
select user_id, username, follower_count from users where user_id = 2;

-- alice hủy follow bob
delete from friendships where follower_id = 1 and followee_id = 2;

-- kiểm tra lại follower_count của bob (phải giảm xuống còn 1)
select user_id, username, follower_count from users where user_id = 2;