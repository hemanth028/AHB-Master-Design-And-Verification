mailbox gen2bfm=new();
mailbox mon2cov=new();
mailbox mon2sbd=new();

class ahb_common;
		static int match;
		static int mismatch;
		static int tran_end;//end of tranfer
		static int count = 5;
		static bit gen_done = 0;		
endclass
