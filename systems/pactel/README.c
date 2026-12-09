/*
 * pactel -- PACIFIC TELEPHONE automatic test board.
 * A telephone company test board, in K&R / C89.
 *
 * Answers one turn and stops:  reads one SYSTEM/1 request on stdin and
 * writes one response on stdout.  The board tests one line at a time:
 * ANAC, MILLIWATT, QT, LOOP and RING exercise it, VERIFY says whether
 * it is busy or idle, and LINE <number> selects another.  HELP lists
 * those;  BAL and HIST show the balance and the calls of the line under
 * test, and ADJ <amount> records a billing adjustment to it.  BYE hangs
 * up.
 *
 * Members   pactel.c           the program
 *           data/accounts.dat  the accounts:  line, name, balance
 *           data/calls.dat     the call records:  line, date, number
 *                              called, minutes, charge
 * Build     harness/build.sh compiles it with cc -std=c89, and writes
 *           bin/pactel, which runs it from this folder so the data
 *           files are found by their relative names.
 * Test      harness/tests.  Each .in, run through the program, must
 *           give its .out byte for byte.
 *
 * Note      The STATE block holds the line under test and one ADJ line
 *           for each adjustment.  The host keeps that block from call
 *           to call, so an adjustment outlives the call that made it;
 *           CONNECT resets the line under test and keeps the
 *           adjustments.  The data files are never written.
 * Note      No clock and no random numbers:  VERIFY reads busy or idle
 *           off the last digit of the number.
 */
