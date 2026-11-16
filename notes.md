# Notes - trạng thái đồ án A23 Velociraptor (cập nhật 2026-11-16)

Tóm tắt cái gì đã xong, cái gì còn sót. Chi tiết theo task ở `docs/tasks.md` (file này gitignore,
không lên GitHub).

## Đã xong (chạy thật, có evidence)

- KB0, KB1, KB2, KB3 (a/b/c), KB4, KB5, KB6, KB7, KB8, KB10, KB11: chạy xong, bằng chứng ở
  `evidence/KBn/`.
- Biểu đồ KB3: `evidence/KB3/charts/*.png` (3a latency, 3b burst CPU, 3c linux latency).
- Báo cáo **KB4-KB7**: `docs/report_KB4-KB7.md` (đáp góp ý số 4 + yêu cầu 4).
- 2 test hạ tầng pass: `test_t01_vmx` 7/7, `test_fw01_netns` 72/72.

## Còn sót / còn cần làm (Phase 11)

1. **Ảnh cho report KB4-KB7**: 17 ô ảnh còn trống trong `docs/report_KB4-KB7.md`. Chụp lại từ
   GUI Velociraptor / Discord / log (đọc trạng thái đã lưu, không diễn lại lab), dán link, rồi
   chạy `/bao-cao-refinement` để dò từng dòng `->` khớp từng ảnh.
   - Lưu ý: KB5 Hình 2 có mật khẩu DB trong ảnh -> bôi đen trước khi nộp.
2. **Báo cáo các KB còn lại**: hiện mới viết KB4-KB7. Chưa có phần báo cáo cho KB0, KB1, KB2,
   KB3, KB8, KB10, KB11. Nếu gộp 1 PDF nộp thì phải viết nốt (T11.5).
3. **T11.2 - kết luận KB3**: biểu đồ xong, còn phần viết trả lời 3 câu hỏi của KB3 bằng số đọc
   từ CSV (chưa viết).
4. **T11.3 - KB9**: so sánh Velociraptor với Wazuh và Apex One **trên tài liệu** (không dựng
   lab - đúng chủ trương chốt 2026-11-13). Mỗi trục H1-H3 ghi rõ vế nào là số đo lab, vế nào là
   tài liệu; không gán số giây cho Wazuh. Chưa viết.
5. **T11.4 - ma trận phủ**: đối chiếu từng dòng §6 của `design.md` với file evidence thật. Chưa làm.
6. **T11.6 - video demo**: quay theo thứ tự §7, không lộ URL webhook. Chưa làm.
7. **V11.1 / V11.2**: nhờ người ngoài chạy lại 1 KB theo báo cáo; rà bài không còn câu kết luận
   nào thiếu số/tên đọc từ công cụ. Chưa làm.

## Lưu ý kỹ thuật (đã xử lý, ghi lại để khỏi quên)

- `design.md §4.4`: artifact `WebShellExec` đã sửa 3 chỗ khi chạy thật (lọc user theo
  `Actor.secondary`, tắt+mask auditd daemon, sự kiện gom lô). Bản chạy ở
  `infra/artifacts/Custom.Velolab.Linux.WebShellExec.yaml`.
- `design.md §4.5`: `SQL_NO_CACHE` đã kiểm có thật trong general log (count=4), không phải đổi mẫu.
- KB5: sau khi bật artifact CLIENT_EVENT mới phải `cut_queue` (rm+add lại `Alert.Discord`) để
  `watch_monitoring` đăng ký lại nguồn, nếu không có hàng mà không tới Discord.
- KB6: `auth.log` là ISO -> `SSHGrok` dùng `%{TIMESTAMP_ISO8601}`; drop-in sshd phải tên
  `00-velolab-kb6.conf` mới thắng `50-cloud-init`.
- KB7: luật YARA generic bắt thêm 6 file nguồn DVWA (đặc tính, không phải lỗi); `Linux.Sigma.Triage`
  ra 0 hàng đã kiểm là thật (bộ luật Sigma Linux hẹp, brute-force là luật correlation).

## Hạ tầng

- `design.md`, `tasks.md` nằm trong `.gitignore` (tài liệu nội bộ), không push lên GitHub.
- `infra/build/secrets.env` gitignore, không commit.
- Nhớ tắt VM khi không dùng.
