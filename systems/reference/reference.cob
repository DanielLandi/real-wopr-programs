       IDENTIFICATION DIVISION.
       PROGRAM-ID. REFERENCE.
      * SYSTEM/1 reference system (docs/systems.md). Reads one SYSTEM/1
      * request on stdin, writes one response on stdout. Stateless per
      * invocation; STATE carries a turn counter to prove the round
      * trip.
      *
      * The language is ANSI X3.23-1985 as cobc -std=cobol85 compiles
      * it, with no intrinsic FUNCTION (those arrived with the 1989
      * amendment). Three things here are outside that standard, all of
      * them where the program meets its host: ORGANIZATION IS LINE
      * SEQUENTIAL, the ASSIGN to the stdin device, and STOP RUN GIVING
      * for the exit status.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
      *    GnuCOBOL's -std=cobol85 dialect disables device mnemonics
      *    (config `device-mnemonics: no`), so `ASSIGN TO KEYBOARD`
      *    opens a literal file named KEYBOARD and blocks forever on
      *    READ instead of reading the redirected stdin. Assign to the
      *    stdin device path directly; this is a GnuCOBOL/host
      *    plumbing detail only - it does not touch the SYSTEM/1 wire
      *    format.
           SELECT SYS-IN ASSIGN TO "/dev/stdin"
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  SYS-IN.
       01  IN-REC              PIC X(256).
       WORKING-STORAGE SECTION.
       01  WS-FS               PIC XX.
       01  WS-CMD              PIC X(16) VALUE SPACES.
       01  WS-STATE-N          PIC 9(4)  VALUE 0.
       01  WS-COUNTER          PIC 9(9)  VALUE 0.
       01  WS-NEXT             PIC 9(9)  VALUE 0.
       01  WS-NEXT-D           PIC Z(8)9.
       01  WS-INPUT            PIC X(240) VALUE SPACES.
       01  WS-INPUT-LEN        PIC 9(4)  VALUE 0.
       01  WS-CTR-START        PIC 9(4)  VALUE 0.
       01  WS-CTR-LEN          PIC 9(4)  VALUE 0.
       01  WS-HAVE-INPUT       PIC X VALUE "N".
       01  WS-TOK              PIC X(16).
       01  WS-EOF              PIC X VALUE "N".
       01  WS-J                PIC 9(4).
      *---------------------------------------------------------------
      * GET-NUMBER's scratch: the text to read, the most digits it may
      * have, and the value. The token is unstrung right-justified so
      * that, zero-filled, it can be tested and read as a number.
      *---------------------------------------------------------------
       01  WS-NUM-SRC          PIC X(256) VALUE SPACES.
       01  WS-NUM-MAX          PIC 9(2)  VALUE 0.
       01  WS-NUM-LEN          PIC 9(4)  VALUE 0.
       01  WS-NUM-TXT          PIC X(9)  JUSTIFIED RIGHT.
       01  WS-NUM-VAL REDEFINES WS-NUM-TXT PIC 9(9).
       01  WS-NUM-REST         PIC X(16) VALUE SPACES.
       01  WS-NUM-OK           PIC X     VALUE "N".
       PROCEDURE DIVISION.
       MAIN.
           OPEN INPUT SYS-IN
      *    Line 1: SYSTEM/1 <id> <COMMAND>
           PERFORM READ-LINE
           IF WS-EOF = "Y" PERFORM PROTOCOL-ERROR END-IF
           UNSTRING IN-REC DELIMITED BY ALL SPACES
               INTO WS-TOK WS-TOK WS-CMD
           END-UNSTRING
      *    Line 2: STATE <n>
           PERFORM READ-LINE
           PERFORM GET-STATE-COUNT
      *    n state lines: the first (if any) is the counter, the rest
      *    are read and discarded. A request that ends inside its own
      *    STATE block is malformed.
           IF WS-STATE-N > 0
               PERFORM READ-LINE
               MOVE IN-REC TO WS-NUM-SRC
               MOVE 9 TO WS-NUM-MAX
               PERFORM GET-NUMBER
               IF WS-NUM-OK NOT = "Y"
                   PERFORM PROTOCOL-ERROR
               END-IF
               MOVE WS-NUM-VAL TO WS-COUNTER
               SUBTRACT 1 FROM WS-STATE-N
               PERFORM READ-LINE WS-STATE-N TIMES
               IF WS-EOF = "Y"
                   PERFORM PROTOCOL-ERROR
               END-IF
           END-IF
      *    optional INPUT line, then END
           PERFORM READ-LINE
           IF IN-REC(1:6) = "INPUT "
               MOVE IN-REC(7:240) TO WS-INPUT
               MOVE "Y" TO WS-HAVE-INPUT
               PERFORM READ-LINE
           END-IF
           CLOSE SYS-IN
           EVALUATE WS-CMD
               WHEN "CONNECT" PERFORM DO-CONNECT
               WHEN "INPUT"   PERFORM DO-INPUT
               WHEN OTHER     PERFORM PROTOCOL-ERROR
           END-EVALUATE
           STOP RUN.
       READ-LINE.
           READ SYS-IN
               AT END MOVE "Y" TO WS-EOF MOVE SPACES TO IN-REC
           END-READ.
      *-----------------------------------------------------------
      * The STATE header, already read into IN-REC: the word STATE,
      * one space, and a count of one to four digits, alone on the
      * line. Anything else is a malformed request.
      *-----------------------------------------------------------
       GET-STATE-COUNT.
           IF IN-REC(1:6) NOT = "STATE "
               PERFORM PROTOCOL-ERROR
           END-IF
           MOVE IN-REC(7:250) TO WS-NUM-SRC
           MOVE 4 TO WS-NUM-MAX
           PERFORM GET-NUMBER
           IF WS-NUM-OK NOT = "Y"
               PERFORM PROTOCOL-ERROR
           END-IF
           MOVE WS-NUM-VAL TO WS-STATE-N.
      *-----------------------------------------------------------
      * Read WS-NUM-SRC as an unsigned integer of at most WS-NUM-MAX
      * digits, starting in its first column, with nothing after it.
      * WS-NUM-OK is "Y" and WS-NUM-VAL the value, or WS-NUM-OK is
      * "N" (no digits, a sign, a letter, too long, a second word).
      *-----------------------------------------------------------
       GET-NUMBER.
           MOVE "N" TO WS-NUM-OK
           MOVE SPACES TO WS-NUM-TXT WS-NUM-REST
           MOVE 0 TO WS-NUM-LEN
           UNSTRING WS-NUM-SRC DELIMITED BY ALL SPACES
               INTO WS-NUM-TXT COUNT IN WS-NUM-LEN
                    WS-NUM-REST
           END-UNSTRING
           IF WS-NUM-LEN > 0 AND WS-NUM-LEN NOT > WS-NUM-MAX
                   AND WS-NUM-REST = SPACES
               INSPECT WS-NUM-TXT REPLACING LEADING SPACES BY ZEROS
               IF WS-NUM-TXT IS NUMERIC
                   MOVE "Y" TO WS-NUM-OK
               END-IF
           END-IF.
       DO-CONNECT.
           DISPLAY "SYSTEM/1 reference OK"
           DISPLAY "STATE 1"
           DISPLAY "0"
           DISPLAY "DISPLAY 2"
           DISPLAY "REFERENCE SYSTEM READY"
           DISPLAY "TYPE ANYTHING; BYE TO HANG UP."
           DISPLAY "PROMPT >"
           DISPLAY "LINE UP"
           DISPLAY "END".
       DO-INPUT.
      *    An INPUT command with no INPUT line is a malformed request:
      *    drop the line rather than echo an empty string
      *    (docs/systems.md 2.4).
           IF WS-HAVE-INPUT NOT = "Y"
               PERFORM PROTOCOL-ERROR
           END-IF
      *    No FUNCTION TRIM in COBOL 85: find the end of the text by
      *    reference modification.
           PERFORM RTRIM-INPUT
           IF WS-INPUT-LEN = 3 AND WS-INPUT(1:3) = "BYE"
               DISPLAY "SYSTEM/1 reference OK"
               DISPLAY "STATE 0"
               DISPLAY "DISPLAY 1"
               DISPLAY "GOODBYE."
               DISPLAY "LINE DROP"
               DISPLAY "END"
           ELSE
               ADD 1 WS-COUNTER GIVING WS-NEXT
               MOVE WS-NEXT TO WS-NEXT-D
               PERFORM LTRIM-COUNTER
               DISPLAY "SYSTEM/1 reference OK"
               DISPLAY "STATE 1"
               DISPLAY WS-NEXT-D(WS-CTR-START:WS-CTR-LEN)
               DISPLAY "DISPLAY 1"
               DISPLAY "[" WS-NEXT-D(WS-CTR-START:WS-CTR-LEN)
                   "] YOU SAID: " WS-INPUT(1:WS-INPUT-LEN)
               DISPLAY "PROMPT >"
               DISPLAY "LINE UP"
               DISPLAY "END"
           END-IF.
       RTRIM-INPUT.
      *    Find the last non-space character in WS-INPUT (fixed
      *    PIC X(240), right-padded); embedded spaces are preserved.
           MOVE 240 TO WS-J
           PERFORM UNTIL WS-J = 0 OR WS-INPUT(WS-J:1) NOT = SPACE
               SUBTRACT 1 FROM WS-J
           END-PERFORM
           MOVE WS-J TO WS-INPUT-LEN
           IF WS-INPUT-LEN = 0
               MOVE 1 TO WS-INPUT-LEN
           END-IF.
       LTRIM-COUNTER.
      *    WS-NEXT-D is zero-suppressed (PIC Z(8)9), so it is
      *    left-padded with spaces; find the first digit.
           MOVE 1 TO WS-CTR-START
           PERFORM UNTIL WS-CTR-START > 9
                   OR WS-NEXT-D(WS-CTR-START:1) NOT = SPACE
               ADD 1 TO WS-CTR-START
           END-PERFORM
           COMPUTE WS-CTR-LEN = 10 - WS-CTR-START.
       PROTOCOL-ERROR.
           DISPLAY "SYSTEM/1 reference OK"
           DISPLAY "STATE 0"
           DISPLAY "DISPLAY 1"
           DISPLAY "PROTOCOL ERROR"
           DISPLAY "LINE DROP"
           DISPLAY "END"
           STOP RUN GIVING 1.
