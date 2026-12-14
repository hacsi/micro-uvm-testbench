//Unit-scope items:
timeunit 1ns;
timeprecision 1ns;

// Bus fabric:
interface BUS_IF (
    input bit CLK
);
    bit [7:0] RDAT; // Read Data
    bit [2:0] WADD, RADD; // Write Address, Read Address
    bit [7:0] WDAT; // Write Data
    bit  WE; // Write Enable

    // modport REG_FILE_MP(input CLK, WE, WADD, RADD, WDAT, output RDAT);
    // modport RISC_CPU_MP(input CLK, RDAT, output WE, WADD, RADD, WDAT);

endinterface: BUS_IF
