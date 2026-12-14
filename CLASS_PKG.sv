package CLASS_PKG;
    // UVM class library:
    import uvm_pkg::*;

    // Virtual interface type:
    typedef virtual BUS_IF VIF_t;

    class DRIVER extends uvm_driver; // Stimulus driving, generating and driving write transactions

        // Randomizable write data:
        rand bit [7:0] DATA;

        // Packetized write data:
        bit [7:0] WPKT [8];

        // Virtual interface bus:
        VIF_t VIF;

        // Named child constructor:
        function new(
            string INAME,
            uvm_component PARENT,
            VIF_t VIF_arg // Driver, monitor only.
        );
            super.new(INAME, PARENT);
            VIF = VIF_arg; // Driver, monitor only
        endfunction: new

        // Write to each register:
        task WRITE_DATA;
            // Write to each address:
            for (int ADDR = 0; ADDR <= 7; ADDR++)
            begin: WRITE_LOOP
                // Set up write prior to clock edge:
                @(negedge VIF.CLK) VIF.WADD = ADDR;
                void'(this.randomize());
                VIF.WDAT = DATA;
                // Capture write packet:
                WPKT[ADDR] = DATA;
                // Write to address at rising clock: 
                @(posedge VIF.CLK);
            end: WRITE_LOOP
        endtask: WRITE_DATA

    endclass: DRIVER

    class MONITOR extends uvm_monitor; // Response observation, reading back register data
        
        // Virtual interface bus:
        VIF_t VIF;

        // Read back data:
        bit [7:0] DATA;
        int MAX;

        // Packetized read data:
        bit [7:0] RPKT [8];

        // Unshuffled address:
        bit [2:0] UN_ADD [8] = '{
            3'h0, 3'h1, 3'h2, 3'h3,
            3'h4, 3'h5, 3'h6, 3'h7
            };
        // Shuffled address:
        bit [2:0] SH_ADD [8] = UN_ADD;

        // Embedded coverage group:
        covergroup CVG;
            // Sample RADD only if WE low:
            RADD_cpt: coverpoint
                VIF.RADD iff (!VIF.WE);
        endgroup: CVG

        // Named child constructor:
        function new(
            string INAME,
            uvm_component PARENT,
            VIF_t VIF_arg // Driver, monitor only.
        );
            super.new(INAME, PARENT);
            VIF = VIF_arg; // Driver, monitor only
            CVG = new();
        endfunction: new

        // Read back in random order:
        task READ_DATA;
            SH_ADD.shuffle;
            //Read from random address:
            foreach (SH_ADD[J])
            begin: READ_LOOP
                ///*inject deliberate hole*/if (SH_ADD[J] == 6) continue;
                // Set up read prior to clock edge:
                @(negedge VIF.CLK) VIF.RADD = SH_ADD[J];
                CVG.sample();
                // Read from address at rising clock:
                @(posedge VIF.CLK) DATA = VIF.RDAT;
                // Copy data in unshuffled order:
                RPKT[SH_ADD[J]] = DATA;
                if (DATA > MAX)
                    MAX = DATA;
            end: READ_LOOP
        endtask: READ_DATA

    endclass: MONITOR

    class SCOREBOARD extends uvm_scoreboard; // Self-checking packets

        // DRV and MON packets:
        bit [7:0]   WPKT [8],
                    RPKT [8];

        // Named child constructor:
        function new(
            string INAME,
            uvm_component PARENT
        );
            super.new(INAME, PARENT);
        endfunction: new

        // Compare WPKT and RPKT:
        task COMPARE_PKT;
            string MSG;

            // Compare arrays of the same type:
            case (WPKT == RPKT)
                1'b0: MSG = "Packets mismatched:";
                1'b1: MSG = "Both packets match:";
            endcase

            // Print comparison results:
            $write(
                "\n%s\n", MSG,
                "WPKT: %p\n", WPKT,
                "RPKT: %p\n", RPKT
            );
        endtask: COMPARE_PKT

        // Confirm MAX independently:
        task CONFIRM_MAX;
            // Queue for .max() result:
            bit [7:0] PKT_MAX[$];

            // Locate maximum element:
            PKT_MAX = RPKT.max;

            // Print confirmation result:
            $write(
                "\n",
                "Confirming maximum: \n",
                "   RPKT maximum value: 8'h%2h\n",
                PKT_MAX[0]
            );
        endtask: CONFIRM_MAX

    endclass: SCOREBOARD

    class ENVIRON extends uvm_env; // Verification components container

        // Environment objects:
        DRIVER DRV;
        MONITOR MON;
        SCOREBOARD SCB;

        // Build environment:
        function new(
            string INAME,
            uvm_component PARENT,
            VIF_t VIF_arg // Driver, monitor only.
        );
            super.new(INAME, PARENT);
            DRV = new("DRV", this, VIF_arg);
            MON = new("MON", this, VIF_arg);
            SCB = new("SCB", this);

            // Print object topology:
            this.print;

        endfunction: new

    endclass: ENVIRON

endpackage: CLASS_PKG
