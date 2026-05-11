use RikkeiClinic;
/**
 * 
 * 1. I/O: 
 *    - In: Mã bệnh nhân, Số tiền (máy cần biết trừ ai, trừ bao nhiêu).
 *    - Out: Thông báo (để người dùng biết thành công hay xịt).
 * 2. So sánh 2 chiến lược:
 *    - Cách 1 (Cứ làm rồi tính): Dễ viết nhưng nguy hiểm. Nếu trừ tiền xong mà máy treo 
 *      trước khi giảm nợ thì bệnh nhân mất tiền oan. Thông báo lỗi cũng rất khó hiểu.
 *    - Cách 2 (Check kỹ rồi mới làm): An toàn tuyệt đối. Phải kiểm tra xem ví có tồn tại 
 *      không, có bị khóa không, tiền có đủ không. Nếu OK hết mới "chốt đơn".
 * 3. Lựa chọn: Chọn cách 2 (Proactive) vì liên quan đến tiền bạc là phải chắc chắn, 
 *    không thể để ví bị âm hay mất tiền vô lý.
 * 4. Luồng xử lý: 
 *    Bắt đầu giao dịch -> Check tiền âm -> Check số dư ví -> Trừ tiền ví -> Giảm nợ -> Commit.
 *    Nếu bất kỳ bước nào lỗi -> Rollback (hủy hết, trả về trạng thái cũ).
 */

delimiter //

create procedure proc_thanh_toan_vi_dien_tu(
    in p_ma_benh_nhan int,
    in p_so_tien decimal(18,2),
    out p_thong_bao varchar(255)
)
begin
    declare v_so_du decimal(18,2);
    declare v_trang_thai varchar(20);

    declare exit handler for sqlexception
    begin
        rollback;
        set p_thong_bao = 'Lỗi hệ thống: Đã hoàn tác để bảo vệ tiền của bạn.';
    end;

    start transaction;

    if p_so_tien <= 0 then
        set p_thong_bao = 'Lỗi: Số tiền không hợp lệ (phải lớn hơn 0)';
        rollback;
    else
        select balance, status into v_so_du, v_trang_thai 
        from wallets where patient_id = p_ma_benh_nhan;

        if v_trang_thai is null then
            set p_thong_bao = 'Lỗi: Không tìm thấy ví điện tử';
            rollback;
        elseif v_trang_thai != 'Active' then
            set p_thong_bao = 'Lỗi: Ví đã bị khóa';
            rollback;
        elseif v_so_du < p_so_tien then
            set p_thong_bao = 'Lỗi: Ví không đủ tiền';
            rollback;
        else
            update wallets 
            set balance = balance - p_so_tien 
            where patient_id = p_ma_benh_nhan;

            update patient_invoices 
            set total_due = total_due - p_so_tien,
                last_updated = now()
            where patient_id = p_ma_benh_nhan;

            commit;
            set p_thong_bao = 'Thanh toán thành công!';
        end if;
    end if;
end //

delimiter ;

-- KIỂM THỬ
set @ket_qua = '';

-- 1. Hợp lệ
call proc_thanh_toan_vi_dien_tu(1, 50000, @ket_qua);
select @ket_qua;

-- 2. Không đủ tiền
call proc_thanh_toan_vi_dien_tu(2, 9999999, @ket_qua);
select @ket_qua;

-- 3. Số tiền âm
call proc_thanh_toan_vi_dien_tu(1, -100, @ket_qua);
select @ket_qua;