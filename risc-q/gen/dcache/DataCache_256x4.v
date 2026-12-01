// Generator : SpinalHDL v1.14.2    git head : c32e39f3bdd26d915a0517e39e821f4df1c7a9bd
// Component : DataCache_256x4
// Git hash  : c32e39f3bdd26d915a0517e39e821f4df1c7a9bd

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
  wire       [1:0]    _zz_fillIssueWord;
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
  wire       [2:0]    IDLE;
  wire       [2:0]    LOOKUP;
  wire       [2:0]    FILL;
  wire       [2:0]    BYPASS;
  wire       [2:0]    RESP;
  wire       [2:0]    MISS;
  reg        [2:0]    state;
  reg        [31:0]   hitData;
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
  reg                 specPend;
  wire                downRsp;
  wire                lookupLaunch;
  wire       [7:0]    _zz_tagRead;
  wire       [19:0]   tagRead;
  reg                 validRead;
  wire       [9:0]    _zz_dataRead;
  wire       [31:0]   dataRead;
  wire                hit;
  reg                 updHit;
  reg                 staleRead;
  reg        [31:0]   patchData;
  reg        [3:0]    patchMask;
  reg        [31:0]   lookupData;
  wire                fillWrite;
  wire       [9:0]    dataWrAddr;
  wire       [31:0]   dataWrData;
  wire       [3:0]    dataWrMask;
  wire                when_DataCache_l269;
  wire                io_down_cmd_fire;
  wire                when_DataCache_l394;
  wire                when_DataCache_l399;
  reg [19:0] tags [0:255];
  reg [7:0] datas_symbol0 [0:1023];
  reg [7:0] datas_symbol1 [0:1023];
  reg [7:0] datas_symbol2 [0:1023];
  reg [7:0] datas_symbol3 [0:1023];
  reg [7:0] _zz_datassymbol_read;
  reg [7:0] _zz_datassymbol_read_1;
  reg [7:0] _zz_datassymbol_read_2;
  reg [7:0] _zz_datassymbol_read_3;

  assign _zz_fillIssueWord = (reqWord + 2'b01);
  assign _zz_io_down_cmd_payload_address = ({4'd0,_zz_io_down_cmd_payload_address_1} <<< 3'd4);
  assign _zz_io_down_cmd_payload_address_1 = (reqAddr >>> 3'd4);
  assign _zz_io_down_cmd_payload_address_3 = ({2'd0,reqWord} <<< 2'd2);
  assign _zz_io_down_cmd_payload_address_2 = {28'd0, _zz_io_down_cmd_payload_address_3};
  assign _zz_io_down_cmd_payload_address_4 = ({4'd0,_zz_io_down_cmd_payload_address_5} <<< 3'd4);
  assign _zz_io_down_cmd_payload_address_5 = (reqAddr >>> 3'd4);
  assign _zz_io_down_cmd_payload_address_7 = ({2'd0,fillIssueWord} <<< 2'd2);
  assign _zz_io_down_cmd_payload_address_6 = {28'd0, _zz_io_down_cmd_payload_address_7};
  assign _zz_tags_port = reqTag;
  assign _zz_datas_port = (updHit || fillWrite);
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
    end else if((state == MISS)) begin
    end else if((state == FILL)) begin
        if(downRsp) begin
          if(when_DataCache_l399) begin
            _zz_1 = 1'b1;
          end
        end
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  assign cacheableUp = ((io_up_cmd_payload_address & (~ 32'h000fffff)) == 32'h80000000);
  assign IDLE = 3'b000;
  assign LOOKUP = 3'b001;
  assign FILL = 3'b010;
  assign BYPASS = 3'b011;
  assign RESP = 3'b100;
  assign MISS = 3'b101;
  assign reqSet = reqAddr[11 : 4];
  assign reqWord = reqAddr[3 : 2];
  assign reqTag = reqAddr[31 : 12];
  assign downRsp = (io_down_rsp_valid && (! specPend));
  assign lookupLaunch = (state == IDLE);
  assign _zz_tagRead = io_up_cmd_payload_address[11 : 4];
  assign tagRead = tags_spinal_port0;
  assign _zz_dataRead = {io_up_cmd_payload_address[11 : 4],io_up_cmd_payload_address[3 : 2]};
  assign dataRead = datas_spinal_port0;
  assign hit = (validRead && (tagRead == reqTag));
  always @(*) begin
    lookupData[7 : 0] = ((staleRead && patchMask[0]) ? patchData[7 : 0] : dataRead[7 : 0]);
    lookupData[15 : 8] = ((staleRead && patchMask[1]) ? patchData[15 : 8] : dataRead[15 : 8]);
    lookupData[23 : 16] = ((staleRead && patchMask[2]) ? patchData[23 : 16] : dataRead[23 : 16]);
    lookupData[31 : 24] = ((staleRead && patchMask[3]) ? patchData[31 : 24] : dataRead[31 : 24]);
  end

  assign fillWrite = (downRsp && (state == FILL));
  assign dataWrAddr = (updHit ? {reqSet,reqWord} : {reqSet,fillWord});
  assign dataWrData = (updHit ? updData : io_down_rsp_payload_data);
  assign dataWrMask = (updHit ? updMask : 4'b1111);
  always @(*) begin
    io_up_cmd_ready = 1'b0;
    if((state == IDLE)) begin
        if(io_up_cmd_valid) begin
          if(when_DataCache_l269) begin
            io_up_cmd_ready = (io_down_cmd_ready && (! specPend));
          end else begin
            io_up_cmd_ready = 1'b1;
          end
        end
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
    end else if((state == FILL)) begin
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_up_rsp_valid = 1'b0;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
    end else if((state == FILL)) begin
        if(downRsp) begin
          if(when_DataCache_l394) begin
            io_up_rsp_valid = 1'b1;
          end
        end
    end else if((state == RESP)) begin
        io_up_rsp_valid = 1'b1;
    end else if((state == BYPASS)) begin
        if(downRsp) begin
          io_up_rsp_valid = 1'b1;
        end
    end
  end

  always @(*) begin
    io_up_rsp_payload_data = io_down_rsp_payload_data;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
    end else if((state == FILL)) begin
        if(downRsp) begin
          if(when_DataCache_l394) begin
            io_up_rsp_payload_data = io_down_rsp_payload_data;
          end
        end
    end else if((state == RESP)) begin
        io_up_rsp_payload_data = hitData;
    end else if((state == BYPASS)) begin
        if(downRsp) begin
          io_up_rsp_payload_data = io_down_rsp_payload_data;
        end
    end
  end

  always @(*) begin
    io_down_cmd_valid = 1'b0;
    if((state == IDLE)) begin
        if(io_up_cmd_valid) begin
          io_down_cmd_valid = (! specPend);
        end
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
        io_down_cmd_valid = (! specPend);
    end else if((state == FILL)) begin
        io_down_cmd_valid = ((fillCount != 3'b100) && (! specPend));
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_write = io_up_cmd_payload_write;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
        io_down_cmd_payload_write = 1'b0;
    end else if((state == FILL)) begin
        io_down_cmd_payload_write = 1'b0;
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_address = io_up_cmd_payload_address;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
        io_down_cmd_payload_address = (_zz_io_down_cmd_payload_address | _zz_io_down_cmd_payload_address_2);
    end else if((state == FILL)) begin
        io_down_cmd_payload_address = (_zz_io_down_cmd_payload_address_4 | _zz_io_down_cmd_payload_address_6);
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_data = io_up_cmd_payload_data;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
        io_down_cmd_payload_data = 32'h0;
    end else if((state == FILL)) begin
        io_down_cmd_payload_data = 32'h0;
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  always @(*) begin
    io_down_cmd_payload_mask = io_up_cmd_payload_mask;
    if((state == IDLE)) begin
    end else if((state == LOOKUP)) begin
    end else if((state == MISS)) begin
        io_down_cmd_payload_mask = 4'b1111;
    end else if((state == FILL)) begin
        io_down_cmd_payload_mask = 4'b1111;
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end

  assign when_DataCache_l269 = ((! cacheableUp) || io_up_cmd_payload_write);
  assign io_down_cmd_fire = (io_down_cmd_valid && io_down_cmd_ready);
  assign when_DataCache_l394 = (! fillAnswered);
  assign when_DataCache_l399 = (fillDone == 3'b011);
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
      specPend <= 1'b0;
      updHit <= 1'b0;
      staleRead <= 1'b0;
    end else begin
      if(io_down_rsp_valid) begin
        specPend <= 1'b0;
      end
      updHit <= (updPend && hit);
      staleRead <= (updHit && ({io_up_cmd_payload_address[11 : 4],io_up_cmd_payload_address[3 : 2]} == {reqSet,reqWord}));
      updPend <= 1'b0;
      if((state == IDLE)) begin
          if(io_up_cmd_valid) begin
            if(when_DataCache_l269) begin
              if(io_down_cmd_fire) begin
                state <= BYPASS;
                if(cacheableUp) begin
                  updPend <= 1'b1;
                end
              end
            end else begin
              state <= LOOKUP;
              specPend <= io_down_cmd_fire;
            end
          end
      end else if((state == LOOKUP)) begin
          fillDone <= 3'b000;
          fillWord <= reqWord;
          fillAnswered <= 1'b0;
          fillCount <= (specPend ? 3'b001 : 3'b000);
          fillIssueWord <= (specPend ? _zz_fillIssueWord : reqWord);
          if(hit) begin
            state <= RESP;
          end else begin
            if(specPend) begin
              state <= FILL;
              specPend <= 1'b0;
            end else begin
              state <= MISS;
            end
          end
      end else if((state == MISS)) begin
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
      end else if((state == FILL)) begin
          if(io_down_cmd_fire) begin
            fillCount <= (fillCount + 3'b001);
            fillIssueWord <= (fillIssueWord + 2'b01);
          end
          if(downRsp) begin
            fillDone <= (fillDone + 3'b001);
            fillWord <= (fillWord + 2'b01);
            if(when_DataCache_l394) begin
              fillAnswered <= 1'b1;
            end
            if(when_DataCache_l399) begin
              valids[reqSet] <= 1'b1;
              state <= IDLE;
            end
          end
      end else if((state == RESP)) begin
          state <= IDLE;
      end else if((state == BYPASS)) begin
          if(downRsp) begin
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
    patchData <= updData;
    patchMask <= updMask;
    if((state == IDLE)) begin
        updData <= io_up_cmd_payload_data;
        updMask <= io_up_cmd_payload_mask;
        if(io_up_cmd_valid) begin
          if(when_DataCache_l269) begin
            if(io_down_cmd_fire) begin
              reqAddr <= io_up_cmd_payload_address;
            end
          end else begin
            reqAddr <= io_up_cmd_payload_address;
          end
        end
    end else if((state == LOOKUP)) begin
        hitData <= lookupData;
    end else if((state == MISS)) begin
    end else if((state == FILL)) begin
    end else if((state == RESP)) begin
    end else if((state == BYPASS)) begin
    end
  end


endmodule
