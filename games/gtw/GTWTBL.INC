C---------------------------------------------------------------------
C  GTWTBL -- COPY MEMBER.  THE TABLES, AS DATA.  COPIED ONLY BY THE
C  BLOCK DATA UNIT GTWTBL (MAIN.F), WHICH IS THE ONE PLACE A FORTRAN
C  77 PROGRAM MAY GIVE A COMMON BLOCK ITS VALUES.  GTWCOM DECLARES
C  THE BLOCKS AND SAYS WHAT EACH TABLE MEANS.  AN ARRAY WITH A SIDE
C  DIMENSION LISTS THE UNITED STATES FIRST, THEN THE SOVIET UNION;
C  THE UNITED STATES' FILE HAS 28 CITIES OF 30, SO ITS LAST TWO
C  PLACES ARE BLANK (OR 0).  A CITY'S NUMBER IS ITS PLACE IN ITS
C  SIDE'S LIST.
C---------------------------------------------------------------------
C
C  THE TARGET FILES:  NAMES, THEN LONGITUDES AND LATITUDES (WHOLE
C  DEGREES, WEST NEGATIVE).
C
      DATA CNAME /
C                                                            US  1
     *   'WASHINGTON', 'NEW YORK', 'LOS ANGELES', 'CHICAGO',
C                                                            US  5
     *   'HOUSTON', 'PHILADELPHIA', 'DETROIT', 'SAN FRANCISCO',
C                                                            US  9
     *   'SEATTLE', 'LAS VEGAS', 'SAN DIEGO', 'DALLAS',
C                                                            US 13
     *   'BOSTON', 'ATLANTA', 'MIAMI', 'DENVER',
C                                                            US 17
     *   'PHOENIX', 'ST. LOUIS', 'MINNEAPOLIS', 'NEW ORLEANS',
C                                                            US 21
     *   'KANSAS CITY', 'SALT LAKE CITY', 'PORTLAND', 'NORFOLK',
C                                                            US 25
     *   'OMAHA', 'COLORADO SPRINGS', 'CHEYENNE', 'GRAND FORKS',
     *   2*' ',
C                                                            SU  1
     *   'MOSCOW', 'LENINGRAD', 'KIEV', 'MINSK',
C                                                            SU  5
     *   'KHARKOV', 'ODESSA', 'SEVASTOPOL', 'MURMANSK',
C                                                            SU  9
     *   'ARKHANGELSK', 'GORKY', 'KAZAN', 'KUIBYSHEV',
C                                                            SU 13
     *   'VOLGOGRAD', 'ROSTOV', 'BAKU', 'TBILISI',
C                                                            SU 17
     *   'SVERDLOVSK', 'CHELYABINSK', 'OMSK', 'NOVOSIBIRSK',
C                                                            SU 21
     *   'TASHKENT', 'ALMA-ATA', 'KRASNOYARSK', 'IRKUTSK',
C                                                            SU 25
     *   'KHABAROVSK', 'VLADIVOSTOK', 'PETROPAVLOVSK', 'RIGA',
C                                                            SU 29
     *   'LVOV', 'MAGADAN' /
      DATA CLON /
C                                                            US  1
     *    -77,  -74, -118,  -88,  -95,  -75,  -83, -122, -122, -115,
C                                                            US 11
     *   -117,  -97,  -71,  -84,  -80, -105, -112,  -90,  -93,  -90,
C                                                            US 21
     *    -95, -112, -123,  -76,  -96, -105, -105,  -97, 2*0,
C                                                            SU  1
     *     37,   30,   31,   28,   36,   31,   34,   33,   41,   44,
C                                                            SU 11
     *     49,   50,   44,   40,   50,   45,   61,   61,   73,   83,
C                                                            SU 21
     *     69,   77,   93,  104,  135,  132,  159,   24,   24,  151 /
      DATA CLAT /
C                                                            US  1
     *     39,   41,   34,   42,   30,   40,   42,   38,   48,   36,
C                                                            US 11
     *     33,   33,   42,   34,   26,   40,   33,   39,   45,   30,
C                                                            US 21
     *     39,   41,   46,   37,   41,   39,   41,   48, 2*0,
C                                                            SU  1
     *     56,   60,   50,   54,   50,   46,   45,   69,   65,   56,
C                                                            SU 11
     *     56,   53,   49,   47,   40,   42,   57,   55,   55,   55,
C                                                            SU 21
     *     41,   43,   56,   52,   48,   43,   53,   57,   50,   60 /
C
C  THE TARGET PLANS, AGAINST EACH SIDE'S FILE (NXTTGT).
C    AGAINST THE U.S.  OMAHA (SAC), COLORADO SPRINGS (NORAD),
C      WASHINGTON, CHEYENNE (WARREN), GRAND FORKS, KANSAS CITY
C      (WHITEMAN), NORFOLK, SAN DIEGO, SEATTLE (BANGOR); THEN NEW
C      YORK, LOS ANGELES ...
C    AGAINST THE USSR  MOSCOW (AND KOZELSK), CHELYABINSK (KARTALY,
C      DOMBAROVSKY), NOVOSIBIRSK (ALEYSK), KRASNOYARSK (UZHUR), GORKY
C      (KOSTROMA), KAZAN (YOSHKAR-OLA), KUIBYSHEV (TATISHCHEVO),
C      MURMANSK, PETROPAVLOVSK, VLADIVOSTOK; THEN LENINGRAD, KIEV ...
C
      DATA PLAN /
C                                                            US  1
     *     25,   26,    1,   27,   28,   21,   24,   11,    9,    2,
C                                                            US 11
     *      3,    4,    6,    7,    8,    5,   12,   13,   18,   19,
C                                                            US 21
     *     14,   15,   16,   17,   20,   23,   22,   10, 2*0,
C                                                            SU  1
     *      1,   18,   20,   23,   10,   11,   12,    8,   27,   26,
C                                                            SU 11
     *      2,    3,    5,   21,    4,   17,    6,   15,   16,   13,
C                                                            SU 21
     *     14,   19,   28,   22,   29,   24,   25,    7,    9,   30 /
C
C  OTHER NAMES FOR THE SAME TARGETS:  KEY (LETTERS ONLY), THE SIDE
C  AND THE CITY IT NAMES.
C
      DATA ALKEY /
     *   'WASHINGTONDC', 'DC', 'NYC', 'NEWYORKCITY',
     *   'MANHATTAN', 'LA', 'SAINTLOUIS', 'VEGAS',
     *   'CLARK', 'KING', 'COOK', 'HARRIS',
     *   'MARICOPA', 'DADE', 'WAYNE', 'SUFFOLK',
     *   'FULTON', 'ORLEANS', 'MULTNOMAH', 'HENNEPIN',
     *   'DOUGLAS', 'ELPASO', 'LARAMIE', 'SALTLAKE',
     *   'JACKSON', 'STALINGRAD', 'ROSTOVONDON', 'KUYBYSHEV',
     *   'ALMATY', 'GORKIY' /
      DATA ALSIDE / 25*USA, 5*USSR /
      DATA ALIDX /
     *     1,   1,   2,   2,   2,   3,  18,  10,  10,   9,
     *     4,   5,  17,  15,   7,  13,  14,  20,  23,  19,
     *    25,  26,  27,  22,  21,  13,  14,  12,  22,  10 /
C
C  THE STATE EACH CITY IS IN, IN THE TARGET FILES' ORDER (FOR THE
C  SOVIET UNION, THE REPUBLIC AS IT WAS NAMED IN 1983), AND THE POSTAL
C  LETTERS OF THE STATES.  KEYS ARE LETTERS ONLY.  A KEY THAT IS ALSO A
C  CITY OR ANOTHER NAME FOR ONE (WASHINGTON, NEW YORK, LA) IS THE STATE
C  WHEN IT FOLLOWS ITS OWN CITY, AND THE CITY ANYWHERE ELSE.
C
      DATA CREGN /
C                                                            US  1
     *   'DISTRICTOFCOLUMBIA', 'NEWYORK', 'CALIFORNIA', 'ILLINOIS',
C                                                            US  5
     *   'TEXAS', 'PENNSYLVANIA', 'MICHIGAN', 'CALIFORNIA',
C                                                            US  9
     *   'WASHINGTON', 'NEVADA', 'CALIFORNIA', 'TEXAS',
C                                                            US 13
     *   'MASSACHUSETTS', 'GEORGIA', 'FLORIDA', 'COLORADO',
C                                                            US 17
     *   'ARIZONA', 'MISSOURI', 'MINNESOTA', 'LOUISIANA',
C                                                            US 21
     *   'MISSOURI', 'UTAH', 'OREGON', 'VIRGINIA',
C                                                            US 25
     *   'NEBRASKA', 'COLORADO', 'WYOMING', 'NORTHDAKOTA',
     *   2*' ',
C                                                            SU  1
     *   'RUSSIA', 'RUSSIA', 'UKRAINE', 'BYELORUSSIA',
C                                                            SU  5
     *   'UKRAINE', 'UKRAINE', 'UKRAINE', 'RUSSIA',
C                                                            SU  9
     *   'RUSSIA', 'RUSSIA', 'RUSSIA', 'RUSSIA',
C                                                            SU 13
     *   'RUSSIA', 'RUSSIA', 'AZERBAIJAN', 'GEORGIA',
C                                                            SU 17
     *   'RUSSIA', 'RUSSIA', 'RUSSIA', 'RUSSIA',
C                                                            SU 21
     *   'UZBEKISTAN', 'KAZAKHSTAN', 'RUSSIA', 'RUSSIA',
C                                                            SU 25
     *   'RUSSIA', 'RUSSIA', 'RUSSIA', 'LATVIA',
C                                                            SU 29
     *   'UKRAINE', 'RUSSIA' /
      DATA CABBR /
     *   'DC', 'NY', 'CA', 'IL', 'TX', 'PA', 'MI', 'CA', 'WA', 'NV',
     *   'CA', 'TX', 'MA', 'GA', 'FL', 'CO', 'AZ', 'MO', 'MN', 'LA',
     *   'MO', 'UT', 'OR', 'VA', 'NE', 'CO', 'WY', 'ND', 2*' ',
     *   30*' ' /
C
C  THE LAUNCH FIELDS:  NAME (LETTERS ONLY, AS THE FEED SPELLS IT),
C  LONGITUDE, LATITUDE.
C
      DATA FNAME /
C                                                            US  1
     *   'MINOT', 'GRANDFORKS', 'MALMSTROM', 'WARREN',
     *   'WHITEMAN', 'ELLSWORTH', 'MCCONNELL', 'DAVISMONTHAN',
C                                                            SU  1
     *   'KOZELSK', 'TATISHCHEVO', 'DOMBAROVSKY', 'KARTALY',
     *   'ALEYSK', 'UZHUR', 'KOSTROMA', 'YOSHKAROLA' /
      DATA FLON /
     *   -101,  -97, -111, -105,  -94, -103,  -97, -111,
     *     36,   46,   60,   61,   82,   90,   41,   48 /
      DATA FLAT /
     *     48,   48,   47,   41,   39,   44,   38,   32,
     *     54,   52,   51,   53,   53,   55,   58,   57 /
C
C  THE UNIT TABLE:  ID, KIND, SIDE, WHERE IT STARTS AND WHERE IT IS
C  BOUND (LONGITUDE, LATITUDE).
C
      DATA UNID   / 'B-52-01', 'BEAR-01', 'CVN-01', 'KIEV-01' /
      DATA UNKIND / 'AC', 'AC', 'SHIP', 'SHIP' /
      DATA UNSIDE / USA, USSR, USA, USSR /
      DATA UNLON0 / -100, 50, -160, 35 /
      DATA UNLAT0 / 42, 55, 25, 70 /
      DATA UNLON1 / 37, -77, -145, -20 /
      DATA UNLAT1 / 56, 39, 42, 65 /
C
C  THE TWO OUTLINE MAPS, ROW BY ROW:  THE UNITED STATES IN COLUMNS
C  1-34, THE SOVIET UNION IN 35-79.  AN APOSTROPHE IN THE ART IS
C  WRITTEN TWICE, AS A FORTRAN CONSTANT SPELLS IT.
C
      DATA MAPUS /
     *   '  --------------------            ',
     *   ' |                    ''-.       ||',
     *   ' |                       ''. .--'' /',
     *   ' |                         V   ./ ',
     *   ' |                            /.  ',
     *   '  :                          /.   ',
     *   '   ''.                       |.    ',
     *   '     ''.                    /.     ',
     *   '       ''-----.            /.      ',
     *   '              ''. .-''''''--''||       ',
     *   '                V.       V.       ',
     *   '                                  ' /
      DATA MAPSU /
     *   '                     .--.                    ',
     *   '                 .-''     ''-.------.-----.    ',
     *   '             .-''                         ''-. ',
     *   '    --.--''''''''''-.-/                          |',
     *   '   /                                      ./ ',
     *   '  |                              .---''''''-''   ',
     *   '  :                            /   .         ',
     *   '  |                        .-''  /|           ',
     *   '  ''.              .----.---''''     / |        ',
     *   '    ''-.  .-.     /              ''-'' V.       ',
     *   '       ''-''  ''. .-''                           ',
     *   '              V                              ' /
C
C  THE SUBMARINES OFF THE AMERICAN COASTS:  MAP ROWS, THEN COLUMNS.
C
      DATA SUBR / 5, 8, 10, 11, 12, 12, 9, 7, 1, 1 /
      DATA SUBC / 1, 2, 4, 9, 21, 31, 32, 33, 30, 33 /
C
C  TEMPO AND THE CODE HUNT'S FLOOR, AT DEFCON 1 .. 5.
C
      DATA TEMPO  / 3, 2, 1, 1, 0 /
      DATA CFLOOR / 9, 8, 5, 2, 0 /
C
C  THE SIDES:  HOW MANY CITIES EACH FILE HOLDS, THE TWO-LETTER
C  SPELLING OF THE STATE AND THE FEED, AND THE NAME THE FEED GIVES.
C
      DATA NCITY  / NUS, NSU /
      DATA SIDNM  / 'US', 'SU' /
      DATA CTRYNM / 'UNITED STATES', 'SOVIET UNION' /
