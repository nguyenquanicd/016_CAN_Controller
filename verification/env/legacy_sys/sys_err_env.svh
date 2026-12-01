// Error-injection environment of the error tests (SYS-C-09 to SYS-C-13): a bit injector counted from the SOF of the
// frame and helpers for the control register. Included inside the module of a test after sys_env.svh.
  localparam logic [31:0] OPTS = 32'h00080000;      // init_bo_en: hardware sets INIT at bus-off
  localparam logic [15:0] R_CTRL = 16'h10, R_STS = 16'h20, R_LEC = 16'h28, R_IRQ = 16'h30,
                          R_TXB_CANCEL = 16'hA4, R_TXB_DONE = 16'hA8, R_TXB_FAIL = 16'hE8;

  // ---- error injector: corrupts one bit of a frame, counted from the SOF
  real t_last_edge = 0.0, t_sof = 0.0;
  int  inj_kind = 0;        // 0 off, 1 force recessive, 2 force dominant, 3 flip the level seen at the bit centre
  int  inj_left = 0;        // frames still to corrupt (-1: every frame)
  real inj_off  = 0.0;      // ns from SOF to the centre of the bit
  real inj_len  = 400.0;    // ns that the bus is forced; a longer pulse covers a sample point moved by a resynchronization
  int  inj_done = 0;
  int  tx0_falls = 0;
  always @(negedge tx0) tx0_falls++;

  task automatic do_inject(input real off, input int kind);
    #(off + 500.0);         // the sample point lies 750 ns after the centre of the bit
    case (kind)
      1: inj_rec = 1'b1;
      2: inj_dom = 1'b1;
      default: if (bus_level) inj_dom = 1'b1; else inj_rec = 1'b1;
    endcase
    #(inj_len);
    inj_rec = 1'b0;
    inj_dom = 1'b0;
  endtask

  always @(bus_level) begin
    real now;
    now = $realtime;
    if (!bus_level && (now - t_last_edge > 15000.0) && now > 5000.0) begin
      t_sof = now;
      if (inj_kind != 0 && inj_left != 0) begin
        if (inj_left > 0) inj_left--;
        inj_done++;
        fork do_inject(inj_off, inj_kind); join_none
      end
    end
    t_last_edge = now;
  end

  // ---- helpers
  task automatic rd(input int n, input logic [15:0] a, output logic [31:0] v);
    n_apb_read(n, a, v);
  endtask
  task automatic set_ctrl(input int n, input logic [31:0] v);
    n_apb_write(n, R_CTRL, v);
  endtask
  task automatic reopen(input int n, input logic [31:0] old_o, input logic [31:0] new_o);
    set_ctrl(n, old_o | 32'h3);
    set_ctrl(n, new_o | 32'h3);
    set_ctrl(n, new_o | 32'h1);
    set_ctrl(n, new_o);
    #30000;                 // the bus integration needs 11 recessive bits (22 us), ISO 6.6.7.5
  endtask
  function automatic frame_t pat(input logic [10:0] id, input logic [3:0] dlc);
    frame_t fp;
    fp = mk_std(id, dlc, 1'b0);
    fp.data = {64{8'h55}};
    return fp;
  endfunction
