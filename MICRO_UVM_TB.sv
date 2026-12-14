//Unit-scope items:
timeunit 1ns;
timeprecision 1ns;

module MICRO_UVM_TB ();
    import CLASS_PKG::*;

    // Test leads:
    bit CLK = 1'b1;
    
    // Cycle counter:
    int CYCLE = 1'b0;

    // Interface-bus instance:
    BUS_IF CABLE(CLK);

    // Register-file instance:
    REG_FILE DUT(CABLE);

    // Environment objects:
    ENVIRON ENV;

    // Generate 100-MHz clock:
    initial
        repeat (20)
        begin: CLOCK
            #5ns CLK = 1'b0;
            #5ns CLK = 1'b1;
            CYCLE++;
        end: CLOCK
    
    initial
    begin: SUITE
        // Build environment:
        ENV = new("ENV", null, CABLE);
        
        // Enable writing:
        CABLE.WE = 1'b1;
        ENV.DRV.WRITE_DATA();

        // Disable writing using NBA:
        CABLE.WE <= 1'b0;
        ENV.MON.READ_DATA();

        // Let last read print finish:
        @(negedge CABLE.CLK)

        // Copy up driver packet:
        ENV.SCB.WPKT = ENV.DRV.WPKT;
        // Copy up monitor packet:
        ENV.SCB.RPKT = ENV.MON.RPKT;

        // Check results:
        ENV.SCB.COMPARE_PKT();
        ENV.SCB.CONFIRM_MAX();

        // Finish run:
        $finish;
    end: SUITE

    initial
    begin: DUMP
        // Print table title:
        localparam string TITLE = "Write/read random data:";
        $display("\n  %s", TITLE);
        $display("  %s",  {TITLE.len{"-"}});
        // Print write operations:
        while (CYCLE < 8)
        //Use $strobe to avoid races:
            @(posedge CLK) $strobe(
            "%5d ns: ", $time,
            "REGS[%1h] <-- 8'h%2h",
            CABLE.WADD, DUT.REGS[CABLE.WADD]
            );
        @(negedge CLK) $strobe; //Skip line.
        // Print read operations:
        while (CYCLE > 7)
        // No race, since writing disabled:
            @(posedge CLK) $write(
                "%5d ns: ", $time,
                "REGS[%1h] --> 8'h%2h\n",
                CABLE.RADD, DUT.REGS[CABLE.RADD]
            );
    end: DUMP
    
    //Print largest stored byte:
    final
    begin: FINAL
        $display("\n     ",
            "MAXIMUM DATA --> 8'h%2h\n", ENV.MON.MAX
        );
        $display("  ",
            "Coverage metric:   %8.2f%%\n",
            ENV.MON.CVG.RADD_cpt.get_coverage()
        );
    end: FINAL

    // Waveform generation
    initial
    begin
        $dumpfile("dump.vcd"); // Tells simulator to output signal values to dump.vcd
        $dumpvars(0, MICRO_UVM_TB); // Record all signals within module
    end

endmodule: MICRO_UVM_TB
