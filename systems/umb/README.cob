      ******************************************************************
      *  UMB.                                                          *
      *  UNION MARINE BANK - SOUTHWEST REGIONAL DATA CENTER.           *
      *  AN INQUIRY DESK:  ACCOUNT SUMMARIES AND RECENT ACTIVITY.      *
      *                                                                *
      *  ANSWERS ONE TURN AND STOPS:  READS ONE SYSTEM/1 REQUEST ON    *
      *  STANDARD INPUT AND WRITES ONE RESPONSE ON STANDARD OUTPUT.    *
      *  THE CALLER IS ASKED TO LOG ON;  NEWS SHOWS THE SERVICE        *
      *  BULLETIN AND NEVER COUNTS AS A TRY.  THE THIRD BAD LOGON      *
      *  DROPS THE LINE.  PAST THE LOGON, ACCT <NUMBER> GIVES AN       *
      *  ACCOUNT SUMMARY, HIST <NUMBER> ITS RECENT ACTIVITY, HELP THE  *
      *  LIST OF ENTRIES, AND BYE SIGNS OFF.                           *
      *                                                                *
      *  MEMBERS   UMB.COB            THE PROGRAM                      *
      *            DATA/ACCOUNTS.DAT  THE ACCOUNT MASTER, ONE CARD     *
      *                               IMAGE AN ACCOUNT                 *
      *            DATA/HISTORY.DAT   THE TRANSACTIONS, BY ACCOUNT     *
      *            README.MD          A NOTE, IN PROSE, ON WHAT EACH   *
      *                               PART IS DRAWN FROM               *
      *  BUILD     HARNESS/BUILD.SH (GNUCOBOL, -STD=COBOL85).  THE     *
      *            PROGRAM IS RUN FROM THIS FOLDER, SO THE DATA FILES  *
      *            ARE FOUND BY THEIR RELATIVE NAMES.                  *
      *  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,  *
      *            MUST GIVE ITS .OUT BYTE FOR BYTE.                   *
      *                                                                *
      *  NOTE      READ ONLY:  NOTHING CHANGES THE DATA FILES.  THE    *
      *            STATE BLOCK CARRIES ONE LINE, THE SESSION:  N0 TO   *
      *            N2 BEFORE THE LOGON, WITH THE TRIES SO FAR, AND Y0  *
      *            AFTER IT.                                           *
      ******************************************************************
