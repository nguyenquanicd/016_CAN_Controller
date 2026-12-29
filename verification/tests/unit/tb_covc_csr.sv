`timescale 1ns/1ps
// Testcase  : tb_covc_csr (implementation review 2026-12-21, coverage closure COV-C)
// Purpose   : the generated register block m_vlsit_csr_canfd alone against its register description, HDS 11.4 and
//             REQ-IF-001. The register table (offsets, repeat groups, rw / rwi / w1c / ro masks, reset values, port
//             names) is generated at build time by verification/env/tools/gen_csr_table.py from spec/csr/debug.json and
//             the port list of the block into verification/sim/covc_csr_table.svh; no value is hard-coded here.
//             Checks, every one by an APB4 read of the register and of the output ports of the fields:
//             1. reset value of every offset (ro inputs driven with their reset value; reserved bits read 0), then
//                random ro inputs (read mux of every ro field);
//             2. per register: all ones, all zeros, 0xA5A5A5A5, 0x5A5A5A5A and walking one; rw / rwi take the write,
//                w1c clears the written ones (set before by the hardware load), ro and reserved bits do not change;
//                after each register the whole map is read back (no aliasing between offsets);
//             3. hardware loads of the rwi and w1c fields alone and in the clock of a software write: rwi = the
//                written lanes win, w1c = the hardware load wins;
//             4. byte strobes with i_slverr_en = 0 (only the selected lanes change, PSTRB = 0 changes nothing);
//             5. PSLVERR with i_slverr_en = 1 for an unaligned address (read and write), a partial strobe, and with
//                i_protect_en = 1 for PPROT[1] = 1; no register changes; PPROT[1] = 0 or i_protect_en = 0 passes;
//             6. reserved offsets (every unmapped word of 0x000..0x3FC, the repeat indexes above the built count,
//                and addresses above the map) read 0 without PSLVERR and ignore writes;
//             7. random accesses against the model, then a reset in the middle: every register back to reset.
//             Built with CSR_PNF_N = 1 and = 8 (PARA_CFD_PNF_*_COUNT, legal 1..8, HDS PARA_CANFD_PN_NUM).
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covc_csr_n1 covc_csr_n8
module tb_covc_csr #(
  parameter logic [31:0] CSR_PNF_N = 32'd4,
  parameter int          SEED      = 1
);
  `include "covc_csr_table.svh"

  int errors = 0, checks = 0;
  logic [31:0] exp_w [CSR_N];   // model of the rw, rwi and w1c bits of every entry

  initial i_clk_apb = 1'b0;
  always #5 i_clk_apb = ~i_clk_apb;
  assign i_clk_reg = i_clk_apb;
  assign i_rst_n_reg = i_rst_n_apb;

  function automatic logic [31:0] wmask(int i);
    return csr_rw(i) | csr_rwi(i) | csr_w1c(i) | csr_w1cs(i) | csr_w1s(i);
  endfunction

  function automatic logic [31:0] lanes(logic [3:0] s);
    return {{8{s[3]}}, {8{s[2]}}, {8{s[1]}}, {8{s[0]}}};
  endfunction

  // Next value of the writable bits: rw = written lanes; rwi = written lanes, else the hardware load;
  // w1c = the hardware load, else a written one of a selected lane clears; w1cs = a hardware set bit wins over a
  // written one and over the hardware clear; w1s = a written one sets, a written 0 changes nothing.
  function automatic logic [31:0] model_nxt(int i, logic [31:0] old, bit sw, logic [31:0] d, logic [3:0] s,
                                           bit hw, logic [31:0] hd);
    logic [31:0] l, hm, n;
    if (!csr_exists(i)) return old;
    l  = sw ? lanes(s) : '0;
    hm = hw ? csr_hwmask(i) : '0;
    n  = (csr_rw(i)  & ((l & d) | (~l & old)))
       | (csr_rwi(i) & ((l & d) | (~l & ((hm & hd) | (~hm & old)))))
       | (csr_w1c(i) & ((hm & hd) | (~hm & (old & ~(l & d)))))
       | (csr_w1cs(i) & ((hm & hd) | (old & ~(l & d) & ~csr_hwclr(i, hm, hd))))
       | (csr_w1s(i) & ((l & d) | (hm & hd) | (~hm & old)));   // w1s: a written 0 changes nothing
    return n;
  endfunction

  function automatic logic [15:0] offa(int i);
    return 16'(csr_off(i));
  endfunction

  function automatic int find_off(logic [15:0] a);
    for (int i = 0; i < CSR_N; i++) if (csr_off(i) == 32'(a)) return i;
    return -1;
  endfunction

  task automatic fail(string msg);
    errors++;
    if (errors <= 40) $display("ERROR %0t %s", $time, msg);
  endtask

  // One APB4 transfer. hw_i >= 0 drives the hardware load of entry hw_i in the clock in which the block executes
  // the access (the access phase clock of the synchronous block).
  task automatic apb(input bit wr, input logic [15:0] a, input logic [31:0] d, input logic [3:0] s,
                     input logic [2:0] prot, output logic [31:0] rd, output bit err,
                     input int hw_i = -1, input logic [31:0] hw_d = '0);
    int n;
    @(negedge i_clk_apb);
    i_apb_psel = 1'b1; i_apb_penable = 1'b0; i_apb_pwrite = wr; i_apb_paddr = a; i_apb_pwdata = wr ? d : '0;
    i_apb_pstrb = wr ? s : 4'h0; i_apb_pprot = prot;
    @(negedge i_clk_apb);
    i_apb_penable = 1'b1;
    if (hw_i >= 0) csr_hw_drive(hw_i, csr_hwmask(hw_i), hw_d);
    n = 0;
    while (!o_apb_pready) begin
      @(negedge i_clk_apb);
      if (hw_i >= 0) csr_hw_clear();
      if (++n > 20) begin fail($sformatf("no PREADY at 0x%04h", a)); break; end
    end
    if (hw_i >= 0) csr_hw_clear();
    rd = o_apb_prdata; err = o_apb_pslverr;
    @(negedge i_clk_apb);
    i_apb_psel = 1'b0; i_apb_penable = 1'b0; i_apb_pwrite = 1'b0;
  endtask

  // Write with full strobes and no error expected; updates the model.
  task automatic wr_reg(int i, logic [31:0] d, logic [3:0] s = 4'hF, int hw = 0, logic [31:0] hd = '0);
    logic [31:0] rd; bit err;
    apb(1'b1, offa(i), d, s, 3'b000, rd, err, hw ? i : -1, hd);
    checks++;
    if (err) fail($sformatf("%s: PSLVERR on a legal write", csr_name(i)));
    exp_w[i] = model_nxt(i, exp_w[i], 1'b1, d, s, hw != 0, hd);
  endtask

  function automatic logic [31:0] exp_read(int i);
    if (!csr_exists(i)) return '0;
    return (exp_w[i] & wmask(i)) | (csr_ro_value(i) & csr_ro(i)) | (csr_rst(i) & csr_konst(i));
  endfunction

  task automatic chk_reg(int i, string tag);
    logic [31:0] rd, e; bit err;
    apb(1'b0, offa(i), '0, 4'h0, 3'b000, rd, err);
    e = exp_read(i);
    checks++;
    if (err) fail($sformatf("%s %s: PSLVERR on a read", tag, csr_name(i)));
    if (rd !== e) fail($sformatf("%s %s @0x%03h: read %08h expected %08h (rw %08h rwi %08h w1c %08h ro %08h)", tag,
                                 csr_name(i), csr_off(i), rd, e, csr_rw(i), csr_rwi(i), csr_w1c(i), csr_ro(i)));
    if (csr_exists(i)) begin
      checks++;
      if (csr_out_value(i) !== (exp_w[i] & wmask(i)))
        fail($sformatf("%s %s: output ports %08h expected %08h", tag, csr_name(i), csr_out_value(i),
                       exp_w[i] & wmask(i)));
    end
  endtask

  task automatic chk_all(string tag);
    for (int i = 0; i < CSR_N; i++) chk_reg(i, tag);
  endtask

  task automatic do_reset();
    @(negedge i_clk_apb);
    i_apb_psel = 1'b0; i_apb_penable = 1'b0; i_apb_pwrite = 1'b0; i_apb_paddr = '0; i_apb_pwdata = '0;
    i_apb_pstrb = '0; i_apb_pprot = '0;
    i_rst_n_apb = 1'b0;
    repeat (3) @(negedge i_clk_apb);
    i_rst_n_apb = 1'b1;
    for (int i = 0; i < CSR_N; i++) exp_w[i] = csr_rst(i) & wmask(i);
  endtask

  // Hardware load of entry i outside a software access.
  task automatic hw_load(int i, logic [31:0] d);
    @(negedge i_clk_apb);
    csr_hw_drive(i, csr_hwmask(i), d);
    @(negedge i_clk_apb);
    csr_hw_clear();
    exp_w[i] = model_nxt(i, exp_w[i], 1'b0, '0, 4'h0, 1'b1, d);
  endtask

  // Unmapped word offsets of the APB window plus addresses above it.
  logic [15:0] unmapped[$];

  initial begin
    logic [31:0] rd, d, pat;
    bit err;
    int i, j;
    void'($urandom(SEED));
    i_rst_n_apb = 1'b0;
    i_protect_en = 1'b0; i_slverr_en = 1'b1;
    i_apb_psel = 1'b0; i_apb_penable = 1'b0; i_apb_pwrite = 1'b0; i_apb_paddr = '0; i_apb_pwdata = '0;
    i_apb_pstrb = '0; i_apb_pprot = '0;
    csr_hw_clear();
    csr_ro_drive(1'b0);
    if (CSR_WARN != 0) fail($sformatf("%0d register description / port list mismatches (see covc_csr_table.svh)", CSR_WARN));
    for (int a = 0; a < 'h400; a += 4) if (find_off(16'(a)) < 0) unmapped.push_back(16'(a));
    unmapped.push_back(16'h0400); unmapped.push_back(16'h0800); unmapped.push_back(16'h1000);
    unmapped.push_back(16'h8000); unmapped.push_back(16'hFFFC);
    $display("tb_covc_csr: %0d entries, %0d unmapped words, PNF count %0d, seed %0d", CSR_N, unmapped.size(),
             CSR_PNF_N, SEED);
    do_reset();

    // 1. reset values with the ro inputs at their reset value, then random ro inputs
    chk_all("reset");
    csr_ro_drive(1'b1);
    chk_all("ro-random");
    csr_ro_drive(1'b1);
    chk_all("ro-random2");

    // 2. data patterns per register, whole-map read back after each register
    for (i = 0; i < CSR_N; i++) begin
      if (wmask(i) == '0 && csr_exists(i)) continue;
      for (int p = 0; p < 4; p++) begin
        pat = (p == 0) ? 32'hFFFF_FFFF : (p == 1) ? 32'h0 : (p == 2) ? 32'hA5A5_A5A5 : 32'h5A5A_5A5A;
        if ((csr_w1c(i) | csr_w1cs(i)) != '0) hw_load(i, 32'hFFFF_FFFF);
        if (csr_w1s(i) != '0) hw_load(i, (p == 1) ? 32'hFFFF_FFFF : 32'h0);   // a written 0 keeps the ones
        wr_reg(i, pat);
        chk_reg(i, $sformatf("pattern %08h", pat));
      end
      for (int b = 0; b < 32; b++) begin
        if (((wmask(i) >> b) & 1) == 0 && csr_exists(i)) continue;
        if ((csr_w1c(i) | csr_w1cs(i)) != '0) hw_load(i, 32'hFFFF_FFFF);
        if (csr_w1s(i) != '0) hw_load(i, b[0] ? 32'h0 : ~(32'h1 << b));        // the other bits stay
        wr_reg(i, 32'h1 << b);
        chk_reg(i, $sformatf("walk %0d", b));
      end
      if (csr_exists(i)) wr_reg(i, ~csr_rst(i));
      chk_all($sformatf("after %s", csr_name(i)));
    end

    // 3. hardware loads alone and together with a software write
    for (i = 0; i < CSR_N; i++) begin
      if (csr_hwmask(i) == '0 || !csr_exists(i)) continue;
      for (int r = 0; r < 4; r++) begin
        d = $urandom;
        hw_load(i, d);
        chk_reg(i, "hw load");
        wr_reg(i, $urandom, 4'hF, 1, $urandom);
        chk_reg(i, "hw + sw write");
      end
    end

    // 4. byte strobes without error checking
    @(negedge i_clk_apb); i_slverr_en = 1'b0;
    for (int r = 0; r < 600; r++) begin
      i = $urandom_range(CSR_N - 1);
      if ($urandom_range(3) == 0 && csr_hwmask(i) != '0) hw_load(i, $urandom);
      wr_reg(i, $urandom, 4'($urandom), $urandom_range(3) == 0 && csr_hwmask(i) != '0, $urandom);
      chk_reg(i, "strobe");
    end
    for (i = 0; i < CSR_N; i++) begin
      wr_reg(i, ~exp_read(i), 4'h0);
      chk_reg(i, "strobe 0");
    end
    // unaligned without error checking: no error, no register change, reads 0
    for (int r = 0; r < 40; r++) begin
      i = $urandom_range(CSR_N - 1);
      apb(1'b1, offa(i) | 16'($urandom_range(1, 3)), 32'hFFFF_FFFF, 4'hF, 3'b000, rd, err);
      checks++; if (err) fail("unaligned write with i_slverr_en = 0 gave PSLVERR");
      apb(1'b0, offa(i) | 16'($urandom_range(1, 3)), '0, 4'h0, 3'b000, rd, err);
      checks++; if (err || rd !== '0) fail($sformatf("unaligned read with i_slverr_en = 0: %08h err %0d", rd, err));
    end
    chk_all("unaligned, no slverr");
    @(negedge i_clk_apb); i_slverr_en = 1'b1;

    // 5. PSLVERR cases: no register change
    for (int r = 0; r < 60; r++) begin
      i = $urandom_range(CSR_N - 1);
      apb(1'b1, offa(i) | 16'($urandom_range(1, 3)), ~exp_read(i), 4'hF, 3'b000, rd, err);
      checks++; if (!err) fail($sformatf("%s: unaligned write without PSLVERR", csr_name(i)));
      apb(1'b0, offa(i) | 16'($urandom_range(1, 3)), '0, 4'h0, 3'b000, rd, err);
      checks++; if (!err) fail($sformatf("%s: unaligned read without PSLVERR", csr_name(i)));
      d = 4'($urandom_range(0, 14));
      apb(1'b1, offa(i), ~exp_read(i), d[3:0], 3'b000, rd, err);
      checks++; if (!err) fail($sformatf("%s: write with PSTRB %h without PSLVERR", csr_name(i), d[3:0]));
      chk_reg(i, "after error");
    end
    @(negedge i_clk_apb); i_protect_en = 1'b1;
    for (int r = 0; r < 60; r++) begin
      i = $urandom_range(CSR_N - 1);
      apb(1'b1, offa(i), ~exp_read(i), 4'hF, 3'($urandom) | 3'b010, rd, err);
      checks++; if (!err) fail($sformatf("%s: protected write with PPROT[1] = 1 without PSLVERR", csr_name(i)));
      apb(1'b0, offa(i), '0, 4'h0, 3'($urandom) | 3'b010, rd, err);
      checks++; if (!err) fail($sformatf("%s: protected read with PPROT[1] = 1 without PSLVERR", csr_name(i)));
      chk_reg(i, "after protection error");
      d = $urandom;
      apb(1'b1, offa(i), d, 4'hF, 3'($urandom) & 3'b101, rd, err);
      checks++; if (err) fail($sformatf("%s: PPROT[1] = 0 write with PSLVERR", csr_name(i)));
      exp_w[i] = model_nxt(i, exp_w[i], 1'b1, d, 4'hF, 1'b0, '0);
      chk_reg(i, "after PPROT[1] = 0 write");
    end
    @(negedge i_clk_apb); i_protect_en = 1'b0;
    for (int r = 0; r < 20; r++) begin
      i = $urandom_range(CSR_N - 1);
      d = $urandom;
      apb(1'b1, offa(i), d, 4'hF, 3'b010 | 3'($urandom), rd, err);
      checks++; if (err) fail($sformatf("%s: PPROT[1] = 1 with i_protect_en = 0 gave PSLVERR", csr_name(i)));
      exp_w[i] = model_nxt(i, exp_w[i], 1'b1, d, 4'hF, 1'b0, '0);
      chk_reg(i, "protection off");
    end
    chk_all("after errors");

    // 6. reserved offsets
    foreach (unmapped[k]) begin
      apb(1'b1, unmapped[k], 32'hFFFF_FFFF, 4'hF, 3'b000, rd, err);
      checks++; if (err) fail($sformatf("write to reserved 0x%04h gave PSLVERR", unmapped[k]));
      apb(1'b0, unmapped[k], '0, 4'h0, 3'b000, rd, err);
      checks++; if (err || rd !== '0) fail($sformatf("reserved 0x%04h read %08h err %0d", unmapped[k], rd, err));
    end
    chk_all("after reserved writes");

    // 7. random accesses, then a reset in the middle
    for (int r = 0; r < 1500; r++) begin
      i = $urandom_range(CSR_N - 1);
      case ($urandom_range(3))
        0: wr_reg(i, $urandom);
        1: if (csr_hwmask(i) != '0) hw_load(i, $urandom);
        2: wr_reg(i, $urandom, 4'hF, csr_hwmask(i) != '0, $urandom);
        default: ;
      endcase
      j = $urandom_range(CSR_N - 1);
      chk_reg(j, "random");
      if (r % 300 == 299) csr_ro_drive(1'b1);
    end
    do_reset();
    chk_all("reset again");

    if (errors == 0) $display("TB PASS checks=%0d PNF=%0d", checks, CSR_PNF_N);
    else $display("TB FAIL errors=%0d checks=%0d", errors, checks);
    $finish;
  end

  initial begin
    #50ms;
    $display("TB FAIL timeout");
    $finish;
  end
endmodule
