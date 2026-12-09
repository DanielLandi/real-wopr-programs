C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = SCREEN (MEMBER OF WOPR)                       *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. EXECUTIVE -- THE ANSWER, AND THE     *
C*                     RESPONSE WRITTEN                              *
C*                                                                   *
C*  FUNCTION         = WHAT GOES ON THE TUBE THIS TURN IS GATHERED   *
C*                     HERE A LINE AT A TIME (WOPROU), AND AT THE    *
C*                     END OF THE TURN THE RESPONSE FRAME IS WRITTEN *
C*                     FROM IT AND FROM THE COMMAREA:  THE STATE     *
C*                     BLOCK, THE DISPLAY WITH THE LINES SKIPPED     *
C*                     ABOVE AND BELOW IT, THE FEED, AND THE CALL OR *
C*                     THE PROMPT.  SYS1LIB WRITES EACH BLOCK.       *
C*                                                                   *
C*  ROUTINES         = THE ANSWER    OUTINI EMIT EMITRW BLANK CLEARS *
C*                     THE RESPONSE  WRRESP WRSTAT                   *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  OUTINI -- AN EMPTY ANSWER:  NOTHING SAID, NO PROMPT, THE LINE    *
C*            KEPT UP, THE USUAL SPACING, NO FEED, NO CALL.          *
C*********************************************************************
      SUBROUTINE OUTINI
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPROU.INC'
C
      NOUT   = 0
      OUTPRM = '-'
      OUTNOE = .FALSE.
      OUTDRP = .FALSE.
      OUTTRL = 2
      OUTLED = -1
      NFEED  = 0
      PDFRST = 1
      CLKLN  = 1
      CLKTEN = 0
      CLKLVL = 0
      RAWLST = .FALSE.
      CALLPR = '-'
      NCALLP = 0
      RETURN
      END
C*********************************************************************
C*  EMIT -- ONE LINE OF THE ANSWER, IN W.O.P.R.'S OWN VOICE.  WHAT   *
C*          DOES NOT FIT IN OUTLN IS DROPPED.  CHANGES NOUT, OUTLN   *
C*          AND RAWLST.                                              *
C*********************************************************************
      SUBROUTINE EMIT (TEXT)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPROU.INC'
      CHARACTER TEXT*(*)
C
      IF (NOUT .GE. MAXOU) RETURN
      NOUT = NOUT + 1
      OUTLN(NOUT) = TEXT
      RAWLST = .FALSE.
      RETURN
      END
C*********************************************************************
C*  EMITRW -- ONE LINE OF A GAME'S OWN DISPLAY.  CHANGES NOUT, OUTLN *
C*            AND RAWLST.                                            *
C*********************************************************************
      SUBROUTINE EMITRW (TEXT)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPROU.INC'
      CHARACTER TEXT*(*)
C
      IF (NOUT .GE. MAXOU) RETURN
      NOUT = NOUT + 1
      OUTLN(NOUT) = TEXT
      RAWLST = .TRUE.
      RETURN
      END
C*********************************************************************
C*  BLANK -- THE BLANK LINE THAT SEPARATES TWO BLOCKS OF THE ANSWER. *
C*           NOTHING SEPARATES THE FIRST BLOCK FROM WHAT IS NOT      *
C*           THERE.                                                  *
C*********************************************************************
      SUBROUTINE BLANK
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPROU.INC'
C
      IF (NOUT .EQ. 0) RETURN
      CALL EMIT (' ')
      RETURN
      END
C*********************************************************************
C*  CLEARS -- .TRUE. FOR A LINE THAT CLEARS THE SCREEN BEFORE IT     *
C*            PRINTS ANYTHING (THE SHIFT CODES AND THE HOLDS IN      *
C*            FRONT OF THE FORM FEED PRINT NOTHING).                 *
C*********************************************************************
      LOGICAL FUNCTION CLEARS (LINE)
      INCLUDE 'S1CTL.INC'
      CHARACTER LINE*(*), C*1
      INTEGER J, LENTRM
C
      CLEARS = .FALSE.
      DO 100 J = 1, LENTRM (LINE)
         C = LINE(J:J)
         IF (C .EQ. SO .OR. C .EQ. SI .OR. C .EQ. SYN) GO TO 100
         CLEARS = C .EQ. FF
         RETURN
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  WRRESP -- WRITE THE RESPONSE FRAME:  THE HEADER, THE STATE       *
C*            BLOCK, THE DISPLAY, THE FEED, THE CALL OR THE PROMPT,  *
C*            THE LINE'S FATE, END.                                  *
C*********************************************************************
      SUBROUTINE WRRESP
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      INTEGER I, LEAD, TRAIL
      LOGICAL CLEARS
C
      CALL S1OK
      CALL WRSTAT
C
C  A TURN THAT ENDS IN A CALL IS NOT OVER:  WHAT HAS BEEN SAID SO FAR IS
C  PARKED IN HOLD AND NOTHING REACHES THE SCREEN YET.
C
      LEAD = 0
      TRAIL = 0
      IF (NOUT .GT. 0 .AND. CALLPR .EQ. '-') THEN
C
C  ONE LINE SKIPPED BEFORE THE MACHINE ANSWERS;  TWO WHEN IT IS
C  CONVERSATION (THE FILM'S GREETINGS / HELLO. / HOW ARE YOU).  NOTHING
C  ABOVE A SCREEN THAT STARTS BY CLEARING ITSELF.
C
         IF (.NOT. CLEARS (OUTLN(1))) THEN
            LEAD = 1
            IF (MODEIN .EQ. 'JOSHUA') LEAD = 2
         END IF
         IF (OUTLED .GE. 0) LEAD = OUTLED
C
C  ...AND ONE AFTER, WITH THE CURSOR ON THE LINE BELOW IT.  A GAME STILL
C  IN PLAY KEEPS THE CURSOR WHERE ITS DISPLAY ENDED.
C
         IF (.NOT. OUTDRP) THEN
            IF (.NOT. RAWLST .OR. STMODE .NE. 'GAME') TRAIL = OUTTRL
         END IF
      END IF
      CALL S1DISP (OUTLN, NOUT, LEAD, TRAIL)
C
C  WHAT THE INSTRUMENTS SHOULD SHOW, TIMED FROM THE START OF THIS ANSWER
C  IN CHARACTER TIMES -- AFTER THE LINES SKIPPED BEFORE IT, WHICH ARE
C  TYPED.  A TURN THAT IS NOT OVER YET SAYS NOTHING.
C
      IF (NFEED .GT. 0 .AND. CALLPR .EQ. '-') THEN
         CALL S1NUM ('FEED', NFEED)
         DO 100 I = 1, NFEED
            CALL S1AT ((FDAT(I) + 10 * LEAD + 5) / 10, FDWHAT(I))
  100    CONTINUE
      END IF
      IF (CALLPR .NE. '-') THEN
         CALL S1CALL (CALLPR, CALLPY, NCALLP)
      ELSE IF (OUTPRM .NE. '-' .AND. .NOT. OUTDRP) THEN
         CALL S1PRMT (OUTPRM, OUTNOE)
      END IF
      CALL S1LINE (OUTDRP)
      CALL S1END
      RETURN
      END
C*********************************************************************
C*  WRSTAT -- WRITE THE STATE BLOCK:  THE COMMAREA, FOR THE HOST TO  *
C*            SEND BACK UNREAD WITH THE NEXT REQUEST.  ITS FORMAT IS *
C*            IN WOPRCA.                                             *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INTEGER N, I, L
      CHARACTER MODELN*(2*LL+64)
C
      N = 9 + STNHLD
      IF (STNHLD .GT. 0) N = N + 1
      IF (STENDG .NE. '-') N = N + 1
      IF (STTICK .GT. 0) N = N + 1
      IF (STNIMP .GT. 0) N = N + 1 + STNIMP
      CALL S1NUM ('STATE', N)
C
C  THE MODE LINE ALSO TELLS THE HOST, IN ITS LAST TWO WORDS, WHETHER A
C  LOGON IS PENDING AND WHETHER THE BACK DOOR WAS USED.
C
      MODELN = 'MODE '
      L = 5
      CALL APPTRM (MODELN, L, STMODE)
      CALL APPEND (MODELN, L, ' ')
      CALL APPTRM (MODELN, L, STPROG)
      IF (STPEND .NE. '-') THEN
         CALL APPEND (MODELN, L, ' PENDING')
      ELSE
         CALL APPEND (MODELN, L, ' -')
      END IF
      IF (STBACK .NE. 0) THEN
         CALL APPEND (MODELN, L, ' BACKDOOR')
      ELSE
         CALL APPEND (MODELN, L, ' -')
      END IF
      CALL S1PUTL (MODELN, L)
      CALL S1KEY ('PARENT', STPRNT)
      CALL S1NUM ('BACKDOOR', STBACK)
      CALL S1KEY ('PENDING', STPEND)
      CALL S1NUM ('FAILURES', STFAIL)
      CALL S1NUM ('TURNS', STTURN)
      CALL S1KEY ('PHASE', STPHAS)
      CALL S1KEY ('PA1', STPA1)
      CALL S1KEY ('PA2', STPA2)
      IF (STENDG .NE. '-') CALL S1KEY ('ENDING', STENDG)
C
C  HOLD IS COUNTED LIKE EVERY OTHER BLOCK, AND ITS LINES ARE PART OF THE
C  STATE COUNT ABOVE SO THE HOST STORES THEM VERBATIM.
C
      IF (STNHLD .GT. 0) THEN
         CALL S1NUM ('HOLD', STNHLD)
         DO 100 I = 1, STNHLD
            CALL S1PUT (STHOLD(I))
  100    CONTINUE
      END IF
      IF (STTICK .GT. 0) CALL S1NUM ('TICKS', STTICK)
      IF (STNIMP .GT. 0) THEN
         CALL S1NUM ('IMPACT', STNIMP)
         DO 200 I = 1, STNIMP
            CALL S1PUT (STIMP(I))
  200    CONTINUE
      END IF
      RETURN
      END
