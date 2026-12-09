C*********************************************************************
C*  FALKEN'S MAZE.                                                   *
C*  A ONE-PLAYER TEXT MAZE, TWELVE CELLS BY TWELVE.                  *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER STARTS AT THE     *
C*  ENTRANCE (1,1) AND WALKS A CELL AT A TIME WITH N, S, E OR W (OR  *
C*  NORTH, SOUTH, EAST, WEST) TOWARD THE EXIT AT (12,12).  LOOK      *
C*  DESCRIBES THE CELL AGAIN;  MAP DRAWS ONLY THE CELLS SEEN.  A     *
C*  WALL COSTS NO MOVE.  REACHING THE EXIT WINS;  THERE IS NO        *
C*  LOSING.  A MOVE WITH NO INPUT LINE TAKES ONE STEP OF THE         *
C*  SHORTEST PATH OUT.                                               *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE MAZE, THE WALK, THE        *
C*                         SOLVER, AND BLOCK DATA MZDATA             *
C*            MAZCOM.INC   COPY MEMBER.  THE LABYRINTH, THE PLAYER   *
C*                         IN IT, AND THE DISPLAY BEING BUILT        *
C*            MAZDIR.INC   COPY MEMBER.  THE COMPASS:  ONE TABLE OF  *
C*                         DIRECTIONS, SET IN BLOCK DATA MZDATA      *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE SEED, THE POSITION, *
C*            THE MOVES AND THE CELLS VISITED TRAVEL IN THE STATE    *
C*            BLOCK.  THE MAZE ITSELF IS CARVED AFRESH ON EVERY RUN  *
C*            FROM THE SEED, BY A DEPTH-FIRST BACKTRACKER WITH ITS   *
C*            OWN STACK.  EVERY NEW GAME USES SEED 1983, SO EVERY    *
C*            NEW GAME IS THE SAME MAZE.                             *
C*********************************************************************
