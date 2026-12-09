      ******************************************************************
      *  AIRLINE.                                                      *
      *  RESERVATIONS AT AN AGENT SET:  SEATS, NAMES AND A LOCATOR.    *
      *                                                                *
      *  ANSWERS ONE TURN AND STOPS:  READS ONE SYSTEM/1 REQUEST ON    *
      *  STANDARD INPUT AND WRITES ONE RESPONSE ON STANDARD OUTPUT.    *
      *  THE AGENT ASKS AVAILABILITY FOR A DATE AND A CITY PAIR, SELLS *
      *  SEATS FROM A LINE OF IT, ADDS NAMES, DISPLAYS THE RECORD      *
      *  (*R), AND ENDS IT (E) FOR A RECORD LOCATOR;  I IGNORES IT.    *
      *  LIST PSGR AND LIST FLTS PAGE THROUGH THE FILES, NARROWED BY A *
      *  PREFIX, AND MANIFEST LISTS ONE FLIGHT'S PASSENGERS.  HELP     *
      *  LISTS THE ENTRIES;  SO SIGNS OFF.                             *
      *                                                                *
      *  MEMBERS   AIRLINE.COB          THE PROGRAM                    *
      *            DATA/FLIGHTS.DAT     THE FLIGHT FILE, ONE CARD      *
      *                                 IMAGE A FLIGHT                 *
      *            DATA/PASSENGERS.DAT  THE PASSENGER FILE, ONE CARD   *
      *                                 IMAGE A PASSENGER              *
      *  BUILD     HARNESS/BUILD.SH (GNUCOBOL, -STD=COBOL85).  THE     *
      *            PROGRAM IS RUN FROM THIS FOLDER, SO THE DATA FILES  *
      *            ARE FOUND BY THEIR RELATIVE NAMES.                  *
      *  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,  *
      *            MUST GIVE ITS .OUT BYTE FOR BYTE.                   *
      *                                                                *
      *  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE RECORD BEING     *
      *            BUILT (THE AVAIL, SEG AND NAME LINES) AND ANY       *
      *            LISTING IN PROGRESS (LST) TRAVEL IN THE STATE       *
      *            BLOCK.  THE FILES ARE READ INTO TABLES AT EVERY RUN *
      *            AND SCANNED;  NOTHING WRITES TO THEM.               *
      *  NOTE      THE RECORD LOCATOR IS A HASH OF THE RECORD, SO THE  *
      *            SAME RECORD ALWAYS GETS THE SAME LOCATOR.           *
      ******************************************************************
