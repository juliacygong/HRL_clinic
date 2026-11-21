// Generator : SpinalHDL v1.14.2    git head : 0a615c672a842381e0d763cde7d1d7583121a69d
// Component : DataCache_256x4
// Git hash  : f6dd337726b435e447e77c41e837ac18aa4cd43f

`timescale 1ns/1ps

module DataCache_256x4 (
  input  wire          io_up_cmd_valid,
  output reg           io_up_cmd_ready,
  input  wire          io_up_cmd_payload_write,
  input  wire [31:0]   io_up_cmd_payload_address,
  input  wire [31:0]   io_up_cmd_payload_data,
  input  wire [3:0]    io_up_cmd_payload_mask,
  output reg           io_up_rsp_valid,
  output reg  [31:0]   io_up_rsp_payload_data,
  output reg           io_down_cmd_valid,
  input  wire          io_down_cmd_ready,
  output reg           io_down_cmd_payload_write,
  output reg  [31:0]   io_down_cmd_payload_address,
  output reg  [31:0]   io_down_cmd_payload_data,
  output reg  [3:0]    io_down_cmd_payload_mask,
  input  wire          io_down_rsp_valid,
  input  wire [31:0]   io_down_rsp_payload_data,
  input  wire          io_invalidate,
  input  wire          clk,
  input  wire          reset
);

  reg        [19:0]   tags_spinal_port0;
  reg        [31:0]   datas_spinal_port0;
  wire                _zz_datas_port;
  wire       [19:0]   _zz_tags_port;
  wire       [31:0]   _zz_io_down_cmd_payload_address;
  wire       [27:0]   _zz_io_down_cmd_payload_address_1;
  wire       [31:0]   _zz_io_down_cmd_payload_address_2;
  wire       [3:0]    _zz_io_down_cmd_payload_address_3;
  wire       [31:0]   _zz_io_down_cmd_payload_address_4;
  wire       [27:0]   _zz_io_down_cmd_payload_address_5;
  wire       [31:0]   _zz_io_down_cmd_payload_address_6;
  wire       [3:0]    _zz_io_down_cmd_payload_address_7;
  reg                 _zz_1;
  reg        [255:0]  valids;
  wire                cacheableUp;
  wire       [1:0]    IDLE;
  wire       [1:0]    LOOKUP;
  wire       [1:0]    FILL;
  wire       [1:0]    BYPASS;
  reg        [1:0]    state;
  reg        [31:0]   reqAddr;
  wire       [7:0]    reqSet;
  wire       [1:0]    reqWord;
  wire       [19:0]   reqTag;
  reg                 updPend;
  reg        [31:0]   updData;
  reg        [3:0]    updMask;
  reg        [2:0]    fillCount;
  reg        [2:0]    fillDone;
  reg        [1:0]    fillWord;
  reg        [1:0]    fillIssueWord;
  reg                 fillAnswered;
  wire                io_up_cmd_fire;
  wire                lookupLaunch;
  wire       [7:0]    _zz_tagRead;
  wire       [19:0]   tagRead;
  reg                 validRead;
  wire       [9:0]    _zz_dataRead;
  wire       [31:0]   dataRead;
  wire                hit;
  wire                fillWrite;
  wire                updWrite;
  wire       [9:0]    dataWrAddr;
  wire       [31:0]   dataWrData;
  wire       [3:0]    dataWrMask;
  wire                when_DataCache_l204;
  wire                io_down_cmd_fire;
  wire                when_DataCache_l267;
  wire                when_DataCache_l272;
  reg [19:0] tags [0:255];
  reg [7:0] datas_symbol0 [0:1023];
  reg [7:0] datas_symbol1 [0:1023];
  reg [7:0] datas_symbol2 [0:1023];
  reg [7:0] datas_symbol3 [0:1023];
  reg [7:0] _zz_datassymbol_read;
  reg [7:0] _zz_datassymbol_read_1;
  reg [7:0] _zz_datassymbol_read_2;
  reg [7:0] _zz_datassymbol_read_3;

  assign _zz_io_down_cmd_payload_address = ({4'd0,_zz_io_down_cmd_payload_address_1} <<< 3'd4);
  assign _zz_io_down_cmd_payload_address_1 = (reqAddr >>> 3'd4);
  assign _zz_io_down_cmd_payload_address_3 = ({2'd0,reqWord} <<< 2'd2);
  assign _zz_io_down_cmd_payload_address_2 = {28'd0, _zz_io_down_cmd_payload_address_3};
  assign _zz_io_down_cmd_payload_address_4 = ({4'd0,_zz_io_down_cmd_payload_address_5} <<< 3'd4);
  assign _zz_io_down_cmd_payload_address_5 = (reqAddr >>> 3'd4);
  assign _zz_io_down_cmd_payload_address_7 = ({2'd0,fillIssueWord} <<< 2'd2);
  assign _zz_io_down_cmd_payload_address_6 = {28'd0, _zz_io_down_cmd_payload_address_7};
  assign _zz_tags_port = reqTag;
  assign _zz_datas_port = (updWrite || fillWrite);
  always @(posedge clk) begin
    if(lookupLaunch) begin
      tags_spinal_port0 <= tags[_zz_tagRead];
    end
  end

  always @(posedge clk) begin
    if(_zz_1) begin
      tags[reqSet] <= _zz_tags_port;
    end
  end

  always @(*) begin
    datas_spinal_port0 = {_zz_datassymbol_read_3, _zz_datassymbol_read_2, _zz_datassymbol_read_1, _zz_datassymbol_read};
  end
  always @(posedge clk) begin
    if(lookupLaunch) begin
      _zz_datassymbol_read <= datas_symbol0[_zz_dataRead];
      _zz_datassymbol_read_1 <= datas_symbol1[_zz_dataRead];
      _zz_datassymbol_read_2 <= datas_symbol2[_zz_dataRead];
      _zz_datassymbol_read_3 <= datas_symbol3[_zz_dataRead];
    end
  end

  always @(posedge clk) begin
    if(dataWrMask[0] && _zz_datas_port) begin
      datas_symbol0[dataWrAddr] <= dataWrData[7 : 0];
    end
    if(dataWrMask[1] && _zz_datas_port) begin
      datas_symbol1[dataWrAddr] <= dataWrData[15 : 8];
    end
    if(dataWrMask[2] && _zz_datas_port) begin
      datas_symbol2[dataWrAddr] <= dataWrData[23 : 16];
    end
    if(dataWrMask[3] && _zz_datas_port) begin
      datas_symbol3[dataWrAddr] <= dataWrData[31 : 24];
    end
  end

  always @(*) begin
    _zz_1 = 1'b0;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == FILL)) begin
        if(io_down_rsp_valid) begin
          if(when_DataCache_l272) begin
            _zz_1 = 1'b1;
          end
        end
    end else if((state == BYPASS)) begin
    end
  end

  assign cacheableUp = ((io_up_cmd_payload_address & (~ 32'h000fffff)) == 32'h80000000);
  assign IDLE = 2'b00;
  assign LOOKUP = 2'b01;
  assign FILL = 2'b10;
  assign BYPASS = 2'b11;
  assign reqSet = reqAddr[11 : 4];
  assign reqWord = reqAddr[3 : 2];
  assign reqTag = reqAddr[31 : 12];
  assign io_up_cmd_fire = (io_up_cmd_valid && io_up_cmd_ready);
  assign lookupLaunch = (io_up_cmd_fire && cacheableUp);
  assign _zz_tagRead = io_up_cmd_payload_address[11 : 4];
  assign tagRead = tags_spinal_port0;
  assign _zz_dataRead = {io_up_cmd_payload_address[11 : 4],io_up_cmd_payload_address[3 : 2]};
  assign dataRead = datas_spinal_port0;
  assign hit = (validRead && (tagRead == reqTag));
  assign fillWrite = (io_down_rsp_valid && (state == FILL));
  assign updWrite = (updPend && hit);
  assign dataWrAddr = (updWrite ? {reqSet,reqWord} : {reqSet,fillWord});
  assign dataWrData = (updWrite ? updData : io_down_rsp_payload_data);
  assign dataWrMask = (updWrite ? updMask : 4'b1111);
  always @(*) begin
    io_up_cmd_ready = 1'b0;
    if((state == IDLE)) begin
        if(io_up_cmd_valid) begin
          if(when_DataCache_l204) begin
            io_up_cmd_ready = io_down_cmd_ready;
          end else begin
            io_up_cmd_ready = 1'b1;
          end
        end
    end else if((state == LOOKUP)) begin
    end else if((state == FILL)) begin
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_up_rsp_valid = 1'b0;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
        if(hit) begin
          io_up_rsp_valid = 1'b1;
        end
    end else if((state == FILL)) begin
        if(io_down_rsp_valid) begin
          if(when_DataCache_l267) begin
            io_up_rsp_valid = 1'b1;
          end
        end
    end else if((state == BYPASS)) begin
        if(io_down_rsp_valid) begin
          io_up_rsp_valid = 1'b1;
        end
    end
  end

  always @(*) begin
    io_up_rsp_payload_data = io_down_rsp_payload_data;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
        if(hit) begin
          io_up_rsp_payload_data = dataRead;
        end
    end else if((state == FILL)) begin
        if(io_down_rsp_valid) begin
          if(when_DataCache_l267) begin
            io_up_rsp_payload_data = io_down_rsp_payload_data;
          end
        end
    end else if((state == BYPASS)) begin
        if(io_down_rsp_valid) begin
          io_up_rsp_payload_data = io_down_rsp_payload_data;
        end
    end
  end

  always @(*) begin
    io_down_cmd_valid = 1'b0;
    if((state == IDLE)) begin
        if(io_up_cmd_valid) begin
          if(when_DataCache_l204) begin
            io_down_cmd_valid = 1'b1;
          end
        end
    end else if((state == LOOKUP)) begin
        if(!hit) begin
          io_down_cmd_valid = 1'b1;
        end
    end else if((state == FILL)) begin
        io_down_cmd_valid = (fillCount != 3'b100);
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_write = io_up_cmd_payload_write;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
        if(!hit) begin
          io_down_cmd_payload_write = 1'b0;
        end
    end else if((state == FILL)) begin
        io_down_cmd_payload_write = 1'b0;
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_address = io_up_cmd_payload_address;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
        if(!hit) begin
          io_down_cmd_payload_address = (_zz_io_down_cmd_payload_address | _zz_io_down_cmd_payload_address_2);
        end
    end else if((state == FILL)) begin
        io_down_cmd_payload_address = (_zz_io_down_cmd_payload_address_4 | _zz_io_down_cmd_payload_address_6);
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_data = io_up_cmd_payload_data;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
        if(!hit) begin
          io_down_cmd_payload_data = 32'h0;
        end
    end else if((state == FILL)) begin
        io_down_cmd_payload_data = 32'h0;
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_mask = io_up_cmd_payload_mask;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
        if(!hit) begin
          io_down_cmd_payload_mask = 4'b1111;
        end
    end else if((state == FILL)) begin
        io_down_cmd_payload_mask = 4'b1111;
    end else if((state == BYPASS)) begin
    end
  end

  assign when_DataCache_l204 = ((! cacheableUp) || io_up_cmd_payload_write);
  assign io_down_cmd_fire = (io_down_cmd_valid && io_down_cmd_ready);
  assign when_DataCache_l267 = (! fillAnswered);
  assign when_DataCache_l272 = (fillDone == 3'b011);
  always @(posedge clk or posedge reset) begin
    if(reset) begin
      valids <= 256'h0;
      state <= IDLE;
      updPend <= 1'b0;
      fillCount <= 3'b000;
      fillDone <= 3'b000;
      fillWord <= 2'b00;
      fillIssueWord <= 2'b00;
      fillAnswered <= 1'b0;
    end else begin
      updPend <= 1'b0;
      if((state == IDLE)) begin
          if(io_up_cmd_valid) begin
            if(when_DataCache_l204) begin
              if(io_down_cmd_fire) begin
                state <= BYPASS;
                if(cacheableUp) begin
                  updPend <= 1'b1;
                end
              end
            end else begin
              state <= LOOKUP;
            end
          end
      end else if((state == LOOKUP)) begin
          if(hit) begin
            state <= IDLE;
          end else begin
            state <= FILL;
            fillDone <= 3'b000;
            fillWord <= reqWord;
            fillAnswered <= 1'b0;
            valids[reqSet] <= 1'b0;
            if(io_down_cmd_fire) begin
              fillCount <= 3'b001;
              fillIssueWord <= (reqWord + 2'b01);
            end else begin
              fillCount <= 3'b000;
              fillIssueWord <= reqWord;
            end
          end
      end else if((state == FILL)) begin
          if(io_down_cmd_fire) begin
            fillCount <= (fillCount + 3'b001);
            fillIssueWord <= (fillIssueWord + 2'b01);
          end
          if(io_down_rsp_valid) begin
            fillDone <= (fillDone + 3'b001);
            fillWord <= (fillWord + 2'b01);
            if(when_DataCache_l267) begin
              fillAnswered <= 1'b1;
            end
            if(when_DataCache_l272) begin
              valids[reqSet] <= 1'b1;
              state <= IDLE;
            end
          end
      end else if((state == BYPASS)) begin
          if(io_down_rsp_valid) begin
            state <= IDLE;
          end
      end
      if(io_invalidate) begin
        valids <= 256'h0;
      end
    end
  end

  always @(posedge clk) begin
    if(lookupLaunch) begin
      validRead <= valids[io_up_cmd_payload_address[11 : 4]];
    end
    if((state == IDLE)) begin
        if(io_up_cmd_valid) begin
          if(when_DataCache_l204) begin
            if(io_down_cmd_fire) begin
              reqAddr <= io_up_cmd_payload_address;
              if(cacheableUp) begin
                updData <= io_up_cmd_payload_data;
                updMask <= io_up_cmd_payload_mask;
              end
            end
          end else begin
            reqAddr <= io_up_cmd_payload_address;
          end
        end
    end else if((state == LOOKUP)) begin
    end else if((state == FILL)) begin
    end else if((state == BYPASS)) begin
    end
  end


endmodule
