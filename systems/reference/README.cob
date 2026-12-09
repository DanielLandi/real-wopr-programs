      ******************************************************************
      *  REFERENCE.                                                    *
      *  THE SMALLEST PROGRAM THAT SPEAKS SYSTEM/1.                    *
      *                                                                *
      *  ANSWERS ONE TURN AND STOPS:  READS ONE SYSTEM/1 REQUEST ON    *
      *  STANDARD INPUT AND WRITES ONE RESPONSE ON STANDARD OUTPUT.    *
      *  ON CONNECT IT SAYS IT IS READY;  EACH LINE TYPED AFTER THAT   *
      *  IS ANSWERED WITH THE TURN NUMBER AND THE LINE ITSELF;  BYE    *
      *  HANGS UP.  A NEW SYSTEM CAN START FROM A COPY OF IT.          *
      *                                                                *
      *  MEMBERS   REFERENCE.COB  THE PROGRAM                          *
      *  BUILD     HARNESS/BUILD.SH (GNUCOBOL, -STD=COBOL85)           *
      *  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,  *
      *            MUST GIVE ITS .OUT BYTE FOR BYTE.                   *
      *                                                                *
      *  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE STATE BLOCK      *
      *            CARRIES ONE LINE, A TURN COUNTER, TO SHOW THE STATE *
      *            GOING OUT AND COMING BACK.                          *
      *  NOTE      THE COMPILER'S COBOL-85 DIALECT HAS NO FUNCTION     *
      *            TRIM, SO LINES ARE TRIMMED BY REFERENCE             *
      *            MODIFICATION (RTRIM-INPUT), AND STANDARD INPUT IS   *
      *            ASSIGNED BY ITS DEVICE PATH.                        *
      ******************************************************************
