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

    //------------------------------------------------------------
    // Assertions: protocol and data-integrity checks on the bus
    //------------------------------------------------------------

    // Shadow copy of what has been written, one entry per register.
    // Updated at the same edge the DUT samples WE/WADD/WDAT.
    bit [7:0] SHADOW [8];
    bit [7:0] VALID;   // One flag per register: written at least once

    always_ff @(posedge CLK)
        if (WE)
        begin
            SHADOW[WADD] <= WDAT;
            VALID[WADD]  <= 1'b1;
        end

    // 1. Data integrity: once a register has been written, reading it
    //    must return the last value written to it.
    A_READ_MATCHES_SHADOW: assert property (
        @(posedge CLK)
            VALID[RADD] |-> (RDAT == SHADOW[RADD])
    ) else $error("%0t: RDAT=%h but last write to REGS[%0d] was %h",
                  $time, RDAT, RADD, SHADOW[RADD]);

    // 2. Write-through: data written at one edge is visible on RDAT at
    //    the next edge, if the read address points at that register.
    A_WRITE_THEN_READ: assert property (
        @(posedge CLK)
            ($past(WE) && (RADD == $past(WADD))) |-> (RDAT == $past(WDAT))
    ) else $error("%0t: RDAT=%h does not match data written on previous edge",
                  $time, RDAT);

    // 3. Driver protocol: back-to-back writes use ascending addresses
    //    (the test writes registers 0 through 7 in order).
    A_WADD_ASCENDING: assert property (
        @(posedge CLK)
            (WE && $past(WE)) |-> (WADD == $past(WADD) + 3'd1)
    ) else $error("%0t: write address not ascending (WADD=%0d)",
                  $time, WADD);

    // 4. Read data cannot change in a cycle with no write and a steady
    //    read address (combinational read must not glitch or drift).
    A_RDAT_STABLE: assert property (
        @(posedge CLK)
            (!$past(WE) && $stable(RADD)) |-> $stable(RDAT)
    ) else $error("%0t: RDAT changed with no write and no address change",
                  $time);

    //------------------------------------------------------------
    // Exercise counters (xsim 2020.1 ignores "cover property", so
    // these prove the checks above were actually exercised)
    //------------------------------------------------------------
    int WTR_HITS, B2B_HITS;   // Antecedent hits for assertions 2 and 3
    int RD_HITS [8];          // Reads per address with writing off
    bit WE_Q;                 // WE and WADD one edge ago
    bit [2:0] WADD_Q;

    always_ff @(posedge CLK)
    begin
        WE_Q   <= WE;
        WADD_Q <= WADD;
        if (WE_Q && (RADD == WADD_Q)) WTR_HITS++;
        if (WE && WE_Q)               B2B_HITS++;
        if (!WE)                      RD_HITS[RADD]++;
    end

    final
    begin
        $display("  Assertion exercise: write-then-read=%0d, back-to-back writes=%0d",
                 WTR_HITS, B2B_HITS);
        foreach (RD_HITS[A])
            $display("    reads of REGS[%0d] with WE low: %0d", A, RD_HITS[A]);
    end

endinterface: BUS_IF
