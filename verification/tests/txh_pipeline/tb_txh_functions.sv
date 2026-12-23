`timescale 1ns/1ps
module tb_txh_functions;
  localparam logic [31:0] PARA_CANFD_TXBUF_MAX=32;
  localparam logic [31:0] LPARA_TXBUF_IDX_W=5;
  localparam logic [31:0] LPARA_KEY_W = 32'd35;
  localparam logic [31:0] LPARA_DIV_STEP_MSB = 32'd5;
  logic [5:0] i_cfd_txb_cfg_ded_num,i_cfd_txb_cfg_fifo_num,reg_fifo_gidx;
  logic [6:0] w_txb_total_cfg;
  logic [31:0] i_cfd_txb_req_req,reg_cache_valid,reg_confirmed,i_cfd_txb_trtx_conf;
  logic [31:0] reg_header0[0:31],reg_header1[0:31];
  logic i_cfd_txb_cfg_qmode,i_cfd_txp_cfg_exp_en,i_cfd_txp_cfg_prio_mode;
  // Packed header views passed to the argument-only RTL functions (DEC-178, R-102).
  logic [32*35-1:0] w_txb_key_flat;
  logic [31:0] w_txb_hdr_trtx;
  logic [31:0] w_key_bad;  // SM-12 entry parity error (random, so that both functions are compared with bad entries too)
  function automatic logic [5:0] f_fifo_head;
    logic [5:0] w_result;
    logic [4:0] w_idx;
    begin
      w_result = '0;
      w_idx = '0;
      if (i_cfd_txb_cfg_fifo_num != 6'd0) begin
        for (int unsigned w_step = 0; w_step < PARA_CANFD_TXBUF_MAX; w_step++) begin
          if (w_step < i_cfd_txb_cfg_fifo_num) begin
            w_idx = 5'(i_cfd_txb_cfg_ded_num +
                       ((reg_fifo_gidx + 6'(w_step)) % i_cfd_txb_cfg_fifo_num));
            if (i_cfd_txb_req_req[LPARA_TXBUF_IDX_W'(w_idx)] && !w_result[5])
              w_result = {1'b1, 5'(w_idx)};
          end
        end
      end
      f_fifo_head = w_result;
    end
  endfunction
  function automatic logic [5:0] f_select_candidate(input logic i_head_valid,
                                                    input logic [4:0] i_head_idx);
    logic [5:0] w_result;
    logic w_candidate;
    logic w_candidate_exp;
    logic w_best_exp;
    logic w_candidate_better;
    logic [28:0] w_candidate_id;
    logic [28:0] w_best_id;
    logic w_candidate_xtd;
    logic w_best_xtd;
    logic [4:0] w_candidate_prio;
    logic [4:0] w_best_prio;
    logic [29:0] w_candidate_key;
    logic [29:0] w_best_key;
    begin
      w_result = '0;
      w_candidate = 1'b0;
      w_candidate_exp = 1'b0;
      w_best_exp = 1'b0;
      w_candidate_better = 1'b0;
      w_candidate_id = '0;
      w_best_id = '0;
      w_candidate_xtd = 1'b0;
      w_best_xtd = 1'b0;
      w_candidate_prio = '0;
      w_best_prio = '0;
      w_candidate_key = '0;
      w_best_key = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        w_candidate = 1'b0;
        if ((w_idx < 32'(w_txb_total_cfg)) && (w_txb_total_cfg <= 7'(PARA_CANFD_TXBUF_MAX)) &&
            i_cfd_txb_req_req[w_idx] && reg_cache_valid[w_idx] &&
            (!reg_header1[w_idx][22] || reg_confirmed[w_idx] || i_cfd_txb_trtx_conf[w_idx])) begin
          if (w_idx < 32'(i_cfd_txb_cfg_ded_num))
            w_candidate = 1'b1;
          else if (i_cfd_txb_cfg_qmode)
            w_candidate = 1'b1;
          else
            w_candidate = i_head_valid & (i_head_idx == 5'(w_idx));
        end
        if (w_candidate) begin
          w_candidate_exp = i_cfd_txp_cfg_exp_en & (i_cfd_txb_cfg_ded_num != 6'd0) & (w_idx == 0);
          w_candidate_id = reg_header0[w_idx][28:0];
          w_candidate_xtd = reg_header0[w_idx][30];
          w_candidate_prio = reg_header1[w_idx][31:27];
          w_candidate_key = {w_candidate_id, w_candidate_xtd};
          w_candidate_better = ~w_result[5];
          if (w_result[5]) begin
            w_best_exp = i_cfd_txp_cfg_exp_en & (i_cfd_txb_cfg_ded_num != 6'd0) & (w_result[4:0] == 5'd0);
            w_best_id = reg_header0[w_result[4:0]][28:0];
            w_best_xtd = reg_header0[w_result[4:0]][30];
            w_best_prio = reg_header1[w_result[4:0]][31:27];
            w_best_key = {w_best_id, w_best_xtd};
            casez ({w_candidate_exp, w_best_exp, i_cfd_txp_cfg_prio_mode,
                    (w_candidate_prio < w_best_prio), (w_candidate_prio == w_best_prio),
                    (w_candidate_key < w_best_key), (w_candidate_key == w_best_key),
                    (w_idx < 32'(w_result[4:0]))})
              8'b10??????: w_candidate_better = 1'b1;
              8'b01??????: w_candidate_better = 1'b0;
              8'b0011????: w_candidate_better = 1'b1;
              8'b00101???: w_candidate_better = (w_idx < 32'(w_result[4:0]));
              8'b000??1??: w_candidate_better = 1'b1;
              8'b000??01?: w_candidate_better = (w_idx < 32'(w_result[4:0]));
              default:    w_candidate_better = 1'b0;
            endcase
          end
          if (w_candidate_better)
              w_result = {1'b1, 5'(w_idx)};
        end
      end
      f_select_candidate = w_result;
    end
  endfunction
  // Choose the earlier valid scan position; nodes carry valid/rank/buffer index.
  function automatic logic [10:0] f_head_pair(input logic [10:0] i_a, i_b);
    begin
      casez ({i_a[10], i_b[10], (i_a[9:5] < i_b[9:5])})
        3'b0??: f_head_pair = i_b;
        3'b10?: f_head_pair = i_a;
        3'b111: f_head_pair = i_a;
        3'b110: f_head_pair = i_b;
        default: f_head_pair = '0;
      endcase
    end
  endfunction

  // Normalize the possibly stale pointer once, then merge head candidates in five tiers.
  // Six fixed subtract steps cover every six-bit pointer; no replicated variable divider.
  function automatic logic [5:0] f_head_candidate;
    logic [10:0] w_rem, w_limit;
    logic [5:0] w_base, w_residue;
    logic [6:0] w_gstep, w_rstep;
    logic [4:0] w_idx;
    logic [10:0] w_node [62:0];
    begin
      w_rem = {5'd0, reg_fifo_gidx};
      w_limit = '0;
      w_base = '0;
      w_residue = '0;
      w_gstep = '0;
      w_rstep = '0;
      w_idx = '0;
      for (int unsigned w_i = 0; w_i < 63; w_i++) w_node[w_i] = '0;
      if (i_cfd_txb_cfg_fifo_num != 6'd0) begin
        for (int unsigned w_bit = 0; w_bit < 6; w_bit++) begin
          w_limit = 11'({5'd0, i_cfd_txb_cfg_fifo_num} << (32'd5 - w_bit));
          if (w_rem >= w_limit)
            w_rem = 11'(w_rem - w_limit);
        end
        w_base = 6'(w_rem);
        for (int unsigned w_step = 0; w_step < PARA_CANFD_TXBUF_MAX; w_step++) begin
          if (w_step < 32'(i_cfd_txb_cfg_fifo_num)) begin
            w_gstep = 7'({1'b0, reg_fifo_gidx} + 7'(w_step));
            w_rstep = 7'({1'b0, w_base} + 7'(w_step));
            // Preserve the original six-bit sum wrap, even after FIFO depth changes.
            casez ({w_gstep[6], (w_rstep >= {1'b0, i_cfd_txb_cfg_fifo_num})})
              2'b1?: w_residue = w_gstep[5:0];
              2'b01: w_residue = 6'(w_rstep - {1'b0, i_cfd_txb_cfg_fifo_num});
              2'b00: w_residue = 6'(w_rstep);
              default: w_residue = '0;
            endcase
            w_idx = 5'(i_cfd_txb_cfg_ded_num + w_residue);
            if (i_cfd_txb_req_req[LPARA_TXBUF_IDX_W'(w_idx)])
              w_node[31 + w_step] = {1'b1, 5'(w_step), w_idx};
          end
        end
      end
      for (int unsigned w_i = 31; w_i > 0; w_i--)
        w_node[w_i - 1] = f_head_pair(w_node[2*w_i - 1], w_node[2*w_i]);
      f_head_candidate = {w_node[0][10], w_node[0][4:0]};
    end
  endfunction

  // Compare local metadata, avoiding a header-array lookup through the previous winner.
  // Ascending rank is express first, then configured priority or CAN key, then index.
  function automatic logic [41:0] f_win_pair(input logic [41:0] i_a, i_b);
    logic [35:0] w_rank_a, w_rank_b;
    begin
      w_rank_a = {~i_a[40], (i_cfd_txp_cfg_prio_mode ? {25'd0, i_a[39:35]} : i_a[34:5]), i_a[4:0]};
      w_rank_b = {~i_b[40], (i_cfd_txp_cfg_prio_mode ? {25'd0, i_b[39:35]} : i_b[34:5]), i_b[4:0]};
      casez ({i_a[41], i_b[41], (w_rank_a < w_rank_b)})
        3'b0??: f_win_pair = i_b;
        3'b10?: f_win_pair = i_a;
        3'b111: f_win_pair = i_a;
        3'b110: f_win_pair = i_b;
        default: f_win_pair = '0;
      endcase
    end
  endfunction

  // Thirty-two leaves preserve all legal builds; unused leaves are invalid, never winners.
  function automatic logic [5:0] f_tree_candidate(input logic i_head_valid,
                                                   input logic [4:0] i_head_idx);
    logic [41:0] w_node [62:0];
    logic w_candidate;
    begin
      w_candidate = 1'b0;
      for (int unsigned w_i = 0; w_i < 63; w_i++) w_node[w_i] = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        w_candidate = 1'b0;
        if ((w_idx < 32'(w_txb_total_cfg)) && (w_txb_total_cfg <= 7'(PARA_CANFD_TXBUF_MAX)) &&
            i_cfd_txb_req_req[w_idx] && reg_cache_valid[w_idx] &&
            (!reg_header1[w_idx][22] || reg_confirmed[w_idx] || i_cfd_txb_trtx_conf[w_idx])) begin
          casez ({(w_idx < 32'(i_cfd_txb_cfg_ded_num)), i_cfd_txb_cfg_qmode})
            2'b1?: w_candidate = 1'b1;
            2'b01: w_candidate = 1'b1;
            2'b00: w_candidate = i_head_valid & (i_head_idx == 5'(w_idx));
            default: w_candidate = 1'b0;
          endcase
        end
        if (w_candidate)
          w_node[31 + w_idx] = {1'b1, (i_cfd_txp_cfg_exp_en &
            (i_cfd_txb_cfg_ded_num != 6'd0) & (w_idx == 0)), reg_header1[w_idx][31:27],
            reg_header0[w_idx][28:0], reg_header0[w_idx][30], 5'(w_idx)};
      end
      for (int unsigned w_i = 31; w_i > 0; w_i--)
        w_node[w_i - 1] = f_win_pair(w_node[2*w_i - 1], w_node[2*w_i]);
      f_tree_candidate = {w_node[0][41], w_node[0][4:0]};
    end
  endfunction

  logic [31:0] seed=32'd20261128;
  function automatic logic [31:0] next_random(input logic [31:0] value);
    logic[31:0] r;
    begin r=value^(value<<13);r=r^(r>>17);r=r^(r<<5);next_random=r;end
  endfunction
  logic [5:0] old_head,new_head,old_win,new_win;
  int unsigned head_checks=0,tree_checks=0;
  initial begin
    for(int unsigned d=0;d<64;d++)for(int unsigned n=0;n<64;n++)for(int unsigned g=0;g<64;g++)begin
      i_cfd_txb_cfg_ded_num=6'(d);i_cfd_txb_cfg_fifo_num=6'(n);reg_fifo_gidx=6'(g);
      seed=next_random(seed);i_cfd_txb_req_req=seed;
      old_head=f_fifo_head();new_head=f_head_candidate(reg_fifo_gidx,i_cfd_txb_cfg_fifo_num,i_cfd_txb_cfg_ded_num,i_cfd_txb_req_req);
      if(old_head!==new_head)$fatal(1,"HEAD FAIL d=%0d n=%0d g=%0d old=%h new=%h",d,n,g,old_head,new_head);
      head_checks++;
    end
    $display("HEAD PASS: %0d encoded d/n/g combinations, deterministic request masks",head_checks);
    for(int unsigned v=0;v<32000;v++)begin
      seed=next_random(seed);i_cfd_txb_cfg_ded_num=6'(seed%33);
      seed=next_random(seed);i_cfd_txb_cfg_fifo_num=6'(seed%(33-int'(i_cfd_txb_cfg_ded_num)));
      if(v%8==0)begin i_cfd_txb_cfg_ded_num=6'd31;i_cfd_txb_cfg_fifo_num=6'd32;end
      w_txb_total_cfg={1'b0,i_cfd_txb_cfg_ded_num}+{1'b0,i_cfd_txb_cfg_fifo_num};
      seed=next_random(seed);reg_fifo_gidx=6'(seed);
      seed=next_random(seed);i_cfd_txb_req_req=seed;
      seed=next_random(seed);reg_cache_valid=(v%2==0)?32'hffffffff:seed;
      seed=next_random(seed);reg_confirmed=seed;
      seed=next_random(seed);i_cfd_txb_trtx_conf=seed;
      seed=next_random(seed);w_key_bad=(v%3==0)?32'd0:(seed&next_random(seed));
      i_cfd_txb_cfg_qmode=seed[0];i_cfd_txp_cfg_exp_en=seed[1];i_cfd_txp_cfg_prio_mode=seed[2];
      for(int unsigned i=0;i<32;i++)begin
        seed=next_random(seed);reg_header0[i]=(v%4==0)?32'd0:seed;
        seed=next_random(seed);reg_header1[i]=(v%4==0)?32'd0:seed;
      end
      old_head=f_fifo_head();
      new_head=f_head_candidate(reg_fifo_gidx,i_cfd_txb_cfg_fifo_num,i_cfd_txb_cfg_ded_num,i_cfd_txb_req_req);
      old_win=f_select_candidate(old_head[5],old_head[4:0]);
      for(int unsigned i=0;i<32;i++)begin
        w_txb_key_flat[i*35+:35]={reg_header1[i][31:27],reg_header0[i][28:0],reg_header0[i][30]};
        w_txb_hdr_trtx[i]=reg_header1[i][22];
      end
      new_win=f_tree_candidate(new_head[5],new_head[4:0],w_txb_total_cfg,i_cfd_txb_cfg_ded_num,
        i_cfd_txb_cfg_qmode,i_cfd_txp_cfg_exp_en,i_cfd_txp_cfg_prio_mode,i_cfd_txb_req_req,
        i_cfd_txb_trtx_conf,reg_cache_valid,w_key_bad,reg_confirmed,w_txb_hdr_trtx,w_txb_key_flat);
      if(old_win!==new_win)$fatal(1,"TREE FAIL vector=%0d old=%h new=%h",v,old_win,new_win);
      tree_checks++;
    end
    $display("TREE PASS: %0d source-function vs tournament vectors",tree_checks);
    $display("TB PASS: %0d function comparisons, 0 mismatches",head_checks+tree_checks);
    $finish;
  end
endmodule
