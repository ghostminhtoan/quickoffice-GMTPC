# OfficeForge (Quick Office GMTPC) — Workflow

## 1. Kiến trúc & Công nghệ
- **UI Framework:** Flutter Windows Desktop (`material_ui`)
- **Core Logic:** Rust (`rust_core`, crate-type `cdylib`/`rlib`)
- **Giao diện:** Hỗ trợ Dark & Light theme, bố cục 2 cột (ODT Configuration bên trái, Product Key & Engine Monitor bên phải).

## 2. Quy tắc bảo mật & mã nguồn
- **Tuyệt đối không hardcode product key thật** vào source code, test, hoặc git.
- Mọi thao tác log/hiển thị product key phải đi qua hàm mask (`mask_product_key` / `maskProductKey`), chỉ giữ 5 ký tự cuối.
- Không commit thư mục build (`rust_core/target/`, `build/`, `publish/`).

## 3. Quy trình Build & Kiểm thử
Trước khi đóng gói hoặc commit:
1. `cargo test --manifest-path "rust_core\Cargo.toml"` (Rust core unit tests)
2. `flutter analyze` (bắt buộc 0 issues)
3. `flutter test` (bắt buộc pass)
4. Chạy `build.bat` để build Rust core release, Flutter Windows release, copy `rust_core.dll`, và đóng gói EXE standalone (khi đã có `scripts\make_sfx.ps1`).

## 4. Quy trình Release Beta
- Chạy `upload beta.bat` để tự động build (nếu chưa có EXE trong `publish\`) và upload bản beta lên GitHub Release.
- Không tự ý push source code lên GitHub khi người dùng chưa yêu cầu.
