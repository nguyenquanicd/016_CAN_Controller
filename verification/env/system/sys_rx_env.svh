// Receive-side environment of the filter and FIFO tests (SYS-C-14, SYS-C-15): configuration of the filter lists and of
// the two Rx FIFOs of a node, filter elements in its message RAM, and one-element reads from either FIFO.
// Included inside the module of a test after sys_env.svh.
  localparam logic [15:0] RX_CTRL = 16'h10, RX_IRQ = 16'h30, RX_IRQ_EN = 16'h34, RX_IRQ_GEN = 16'h44, RX_GFC = 16'h48, RX_XIDAM = 16'h4C,
                          RX_SF = 16'h50, RX_EF = 16'h54, RX_F0 = 16'h58, RX_F1 = 16'h5C,
                          RX_F0_STS = 16'h80, RX_F0_ACK = 16'h84, RX_F1_STS = 16'h88, RX_F1_ACK = 16'h8C;
  // Message RAM map in words: standard filters 0, extended filters 0x10, Rx FIFO 0 0x40, Rx FIFO 1 0x400
  localparam int RX_SF_W = 16'h000, RX_EF_W = 16'h010, RX_F0_W = 16'h040, RX_F1_W = 16'h400, RX_ELEM_W = 19;

  function automatic logic [31:0] mem_rd(input int n, input int a);
    case (n)
      0: return n0.mem[a];
      1: return n1.mem[a];
      default: return n2.mem[a];
    endcase
  endfunction
  task automatic mem_wr(input int n, input int a, input logic [31:0] v);
    case (n)
      0: n0.mem[a] = v;
      1: n1.mem[a] = v;
      default: n2.mem[a] = v;
    endcase
  endtask

  // Filter elements: action 0 disabled, 1 FIFO 0, 2 FIFO 1, 3 reject; type 0 range, 1 dual, 2 mask, 3 disabled
  function automatic logic [31:0] sf_elem(input int action, input int typ, input logic [10:0] id1, input logic [10:0] id2);
    return {3'(action), 2'(typ), id2, 5'd0, id1};
  endfunction
  task automatic put_sf(input int n, input int idx, input int action, input int typ, input logic [10:0] id1, input logic [10:0] id2);
    mem_wr(n, RX_SF_W + idx, sf_elem(action, typ, id1, id2));
  endtask
  task automatic put_ef(input int n, input int idx, input int action, input int typ, input logic [28:0] id1, input logic [28:0] id2);
    mem_wr(n, RX_EF_W + 2 * idx, {3'(action), id1});
    mem_wr(n, RX_EF_W + 2 * idx + 1, {2'(typ), 1'b0, id2});
  endtask

  // Open the configuration, set the lists and the FIFOs, close it again
  task automatic cfg_rx(input int n, input logic [31:0] opts, input int sf_num, input int ef_num,
                        input logic [1:0] anfs, input logic [1:0] anfe,
                        input int f0_num, input int f0_wm, input bit f0_ovw,
                        input int f1_num, input int f1_wm, input bit f1_ovw);
    n_apb_write(n, RX_CTRL, opts | 32'h3);
    n_apb_write(n, RX_GFC, {28'd0, anfe, anfs});
    n_apb_write(n, RX_XIDAM, 32'h1FFFFFFF);
    n_apb_write(n, RX_SF, (32'(sf_num) << 16) | 32'(RX_SF_W));
    n_apb_write(n, RX_EF, (32'(ef_num) << 16) | 32'(RX_EF_W));
    n_apb_write(n, RX_F0, (32'(f0_ovw) << 30) | (32'(f0_wm) << 23) | (32'(f0_num) << 16) | 32'(RX_F0_W));
    n_apb_write(n, RX_F1, (32'(f1_ovw) << 30) | (32'(f1_wm) << 23) | (32'(f1_num) << 16) | 32'(RX_F1_W));
    n_apb_write(n, RX_CTRL, opts | 32'h1);
    n_apb_write(n, RX_CTRL, opts);
    #30000;                 // the bus integration needs 11 recessive bits (22 us), ISO 6.6.7.5
  endtask

  // Read the oldest element of a FIFO of node n and acknowledge it (words and data as for the Rx FIFO 0 task of the node)
  task automatic pop_fifo(input int n, input int fifo, output logic got, output logic [31:0] w0, output logic [31:0] w1,
                          output logic [31:0] w2, output logic [511:0] d);
    logic [31:0] r;
    int gidx, base;
    n_apb_read(n, fifo == 0 ? RX_F0_STS : RX_F1_STS, r);
    got = (r[18:12] != 0);
    gidx = r[5:0];
    w0 = 0; w1 = 0; w2 = 0; d = '0;
    if (got) begin
      base = (fifo == 0 ? RX_F0_W : RX_F1_W) + gidx * RX_ELEM_W;
      w0 = mem_rd(n, base); w1 = mem_rd(n, base + 1); w2 = mem_rd(n, base + 2);
      for (int w = 0; w < 16; w++) d[32*w +: 32] = mem_rd(n, base + 3 + w);
      n_apb_write(n, fifo == 0 ? RX_F0_ACK : RX_F1_ACK, (32'd1 << 8) | 32'(gidx));
    end
  endtask
