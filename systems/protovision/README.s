; ---------------------------------------------------------------------------
; PROTOVISION development BBS
; A software house's bulletin board, in hand-written 6502 assembly.
;
; Answers one turn and stops:  reads one SYSTEM/1 request on standard
; input and writes one response on standard output.  L lists the titles,
; released and pre-release;  I <n> gives one title's details;  A is
; about the company;  Q <n> queues a released title and Q alone shows
; the queue;  G says goodbye and drops the line.
;
; Members   protovision.s  the program:  the request read, the commands,
;                          the response built in a buffer, and the
;                          catalog as a fixed table in RODATA
; Build     harness/build.sh assembles and links it with cl65 for the
;           sim6502 target, and writes bin/protovision, which runs the
;           result under sim65 (both from the cc65 suite).
; Test      harness/tests.  Each .in, run through the program, must give
;           its .out byte for byte.
;
; Note      Nothing is kept between turns.  The queue travels in the
;           STATE block.  No clock and no random numbers.
; Note      Input and output go only through sim65's _read and _write,
;           and exit.  The request buffer is 512 bytes and a command
;           line at most 72;  longer input is refused, not overrun.
; ---------------------------------------------------------------------------
