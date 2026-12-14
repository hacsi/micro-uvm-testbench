//Unit-scope items:
timeunit 1ns;
timeprecision 1ns;
/* REGISTER FILE
   o Eight 8-bit registers.
   o Read, write memory ports.
*/
module REG_FILE (
    // An aggregate cable-compatible port:
    BUS_IF JACK
);

    // Storage array: unpacked local array
    bit [7:0] REGS [8];

    // Write operation:
    always_ff @(posedge JACK.CLK)
    begin: WRITE
        if (JACK.WE)
            REGS[JACK.WADD] <= JACK.WDAT;
    end: WRITE

    //Read operation:
    assign JACK.RDAT = REGS[JACK.RADD];

endmodule: REG_FILE
