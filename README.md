# GoldTrendEA — MT5 XAUUSD M1 Trend-Following EA

Đây là scaffold EA cho MetaTrader 5 (MQL5) theo yêu cầu: trade vàng (XAUUSD) khung M1 theo trend bằng EMA20/EMA50 với filter EMA200 và trailing stop theo ATR. Phiên bản hiện tại dùng lot cố định 0.01 và có một số biện pháp an toàn cơ bản.

File chính:
- Experts/GoldTrendEA.mq5  — EA chính (đã commit trên nhánh scaffold/mt5-gold-trendbot)

Tổng quan chức năng
- Entry: EMA20 cắt EMA50 (dùng giá hiện và giá trước để phát hiện crossover).
- Trend filter: chỉ trade khi EMA20 & EMA50 cùng chiều với EMA200 và giá cùng chiều với EMA200.
- Stop: SL ban đầu = price ± ATR(14) * InpATRMultiplier (mặc định 1.5).
- TP: không đặt TP cố định; dùng trailing stop theo ATR.
- Lot: mặc định dùng lot cố định 0.01 (InpUseFixedLot = true, InpFixedLot = 0.01).
- Lọc nhiễu: ADX threshold (mặc định 20) để tránh trade trong sideway.
- Spread check: không mở lệnh khi spread > InpMaxSpread (mặc định 20 points).
- Circuit breaker: tạm dừng trading nếu lỗ trong 24h vượt InpMaxDailyLossPct (mặc định 5%).
- Giới hạn lệnh đồng thời: InpMaxOrders (mặc định 1).

Danh sách inputs (mặc định)
- InpSymbol: "" (mặc định lấy symbol của chart; đặt nếu broker dùng tên khác như "GOLD"/"XAUUSDm").
- InpTF: PERIOD_M1
- InpEMAFast = 20
- InpEMASlow = 50
- InpEMATrend = 200
- InpATRPeriod = 14
- InpATRMultiplier = 1.5
- InpUseFixedLot = true
- InpFixedLot = 0.01
- InpRiskPercent = 1.0 (chỉ dùng khi InpUseFixedLot = false)
- InpMaxOrders = 1
- InpMagic = 20260712
- InpSlippage = 10 (points)
- InpMaxSpread = 20 (points)
- InpADXThreshold = 20
- InpMaxDailyLossPct = 5.0

Hướng dẫn cài đặt & chạy (quick start)
1. Mở MetaEditor (trong MetaTrader 5).
2. Tạo file mới hoặc mở file Experts/GoldTrendEA.mq5 rồi dán/cập nhật mã từ nhánh scaffold/mt5-gold-trendbot.
3. Compile (F7). Nếu có lỗi, kiểm tra phiên bản MT5/MetaEditor và các hàm sử dụng (CTrade, iMA, iATR, iADX).
4. Mở biểu đồ XAUUSD (kiểm tra tên symbol đúng với broker). Đặt timeframe M1.
5. Kéo EA vào chart hoặc bật từ Navigator -> Experts.
6. Trong cửa sổ inputs, kiểm tra/điều chỉnh InpSymbol, InpFixedLot, InpMaxSpread, InpMaxDailyLossPct…
7. Bật AutoTrading trên MT5 và theo dõi tab Experts / Journal để xem log.

Backtest / Forward test (khuyến nghị)
- Luôn backtest trên Strategy Tester trước khi dùng demo/live.
- Sử dụng chế độ "Every tick" (nếu có data tick) hoặc "Open prices only" để test nhanh.
- Khoảng dữ liệu: thử nhiều giai đoạn (ít nhất 1-2 năm dữ liệu M1 nếu có), kiểm tra bull/bear và sideway periods.
- Kiểm tra:
  - Equity curve (lãng/đột biến)
  - Drawdown tối đa
  - Tỷ lệ thắng/loss và số lệnh
  - Tác động của spread và slippage
- Forward test: chạy EA trên tài khoản demo ít nhất vài tuần với dữ liệu real-time.

Các bước tối ưu đã áp dụng (và lý do)
- ADX filter: giảm tín hiệu giả khi thị trường sideway.
- Spread check: tránh mở lệnh khi chi phí giao dịch lớn.
- Fixed lot 0.01: hạn chế rủi ro lot size theo yêu cầu.
- Circuit breaker daily loss: tránh cháy tài khoản khi chuỗi lỗ.

Gợi ý tối ưu thêm (khuyến nghị tiếp theo)
- Thêm kiểm tra news (tắt EA xung quanh major news về USD/XAU).
- Thêm multi-timeframe trend filter (ví dụ xác nhận EMA200 trên H4 hoặc H1) để tránh tín hiệu ngắn hạn đi ngược với xu hướng lớn.
- Partial TP: đóng một phần vị thế khi đạt 1R, để giảm rủi ro.
- Walk-forward testing hoặc tối ưu có cross-validation để tránh overfitting.
- Lưu log ra file hoặc gửi alert (Telegram) khi mở/đóng/sai lỗi.

Cảnh báo an toàn
- Không chạy EA này trên tài khoản live trước khi đã test kỹ trên demo nhiều tuần/tháng.
- Kiểm tra min/max lot, bước lot, tick value của broker — công thức tính lot dựa trên tick value có thể khác giữa broker.
- Không commit vào repo bất kỳ API key, mật khẩu hay token nào.

Tiếp theo mình sẽ làm (nếu bạn muốn)
- Thêm file README chi tiết (đã làm), và hướng dẫn compile + ví dụ inputs (done).
- Nếu bạn muốn: mình có thể thêm script Python để tự động phân tích kết quả backtest hoặc tạo báo cáo từ file Strategy Tester.
- Thêm alerts Telegram (cần token & chat_id của bạn; hoặc hướng dẫn cách cấu hình trên VPS).

Đường dẫn file trên repo (branch scaffold/mt5-gold-trendbot):
- https://github.com/nguyenvnhieu290302-gif/bottrade/tree/scaffold/mt5-gold-trendbot/Experts/GoldTrendEA.mq5
