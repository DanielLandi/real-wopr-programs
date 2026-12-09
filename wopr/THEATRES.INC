C---------------------------------------------------------------------
C  THEATRES -- COPY MEMBER.  THE THEATRE TABLE, AS DATA:  WHERE EACH
C  STRATEGY OF THE STRATEGY TABLE (SCENARIO.INC) IS FOUGHT, BETWEEN
C  WHOM, AND WITH HOW MUCH.  THE EXECUTIVE PLAYS EVERY ONE OF THEM OUT
C  (PLAYWR, ENDING.F) BEFORE IT PRINTS A ROW'S WINNER, AND THE FIRST
C  ROWS' FLIGHTS GO TO THE WALL OF SCREENS AS THEY ARE PLAYED.  COPIED
C  ONLY BY THE BLOCK DATA UNIT WOPRTB (MAIN.F);  WOPRTB.INC DECLARES THE
C  TABLES, THE REGION CODES AND THE KINDS OF PLACE.
C
C  REGION IS WHO CAN BE A SIDE.  PLACE IS WHAT A SIDE HAS, A CARD A
C  PLACE:  ITS REGION;  LONGITUDE AND LATITUDE IN TENTHS OF A DEGREE,
C  EAST AND NORTH POSITIVE;  AND WHAT IS THERE:
C     KBOAT  A BOAT ON STATION:  IT LAUNCHES, AND CANNOT BE AIMED AT
C     KCITY  A CITY:  A TARGET
C     KBOTH  A ROCKET SITE, OR A CITY WITH WEAPONS OF ITS OWN:  BOTH
C  WITHIN A REGION THE CARDS ARE IN THE ORDER THE OTHER SIDE AIMS AT
C  THEM, AND THE ORDER ITS OWN LAUNCHERS TAKE THEIR TURN.  THE TWO
C  POWERS HAVE THE MOST;  NOBODY ELSE HAS MORE THAN EIGHT.
C
C  THEATR IS THE STRATEGIES, A CARD A STRATEGY, IN THE ORDER OF THE
C  STRATEGY TABLE:  THE SIDE THAT MOVES FIRST;  THE SIDE THAT ANSWERS;
C  THE WARHEADS EACH OF THEM HAS;  AND HOW MANY GO IN ONE SALVO.  WHERE
C  A NAME SAYS WHO FIGHTS WHOM THE CARD SAYS THE SAME.  WHERE IT NAMES
C  ONE COUNTRY, OR A SEA, THE OTHER SIDE IS A NEIGHBOUR ACROSS A BORDER
C  OR THE WATER.  WHERE IT NAMES NOBODY (INADVERTENT INCIDENT), OR ONE
C  OF THE POWERS ALONE, THE TWO POWERS ARE THE SIDES.  THE LAST WORD OF
C  A NAME IS HOW THE WAR IS FOUGHT:  HEAVY, MAXIMUM, MASSIVE AND
C  THEATERWIDE HAVE TWELVE WARHEADS A SIDE, AND MINIMAL, LIGHT, LIMITED
C  AND LOCAL SIX, WHERE THE REST HAVE EIGHT;  SURPRISE, PREEMPTIVE,
C  SUDDEN, DECAPITATING, STRIKE, SURGICAL AND THRUST SEND EVERYTHING IN
C  THE FIRST SALVO, WHERE THE REST SEND FOUR AT A TIME.  THE POWERS
C  THEMSELVES HAVE EIGHTEEN AND SEND SIX -- OR, IN A FIRST STRIKE,
C  TWENTY-FOUR AT ONCE AGAINST THE FOURTEEN THE OTHER KEEPS ON ALERT.
C
C  EACH CARD IS ONE LINE, UNDER A COMMENT THAT NAMES IT.  A STATEMENT
C  MAY RUN TO NINETEEN CONTINUATION LINES, SO EACH TABLE IS GIVEN ITS
C  VALUES IN PIECES OF AT MOST EIGHTEEN CARDS:  EACH PIECE IS AN ARRAY
C  LAID OVER A RUN OF THE TABLE'S CARDS BY EQUIVALENCE, AND FILLED BY A
C  DATA STATEMENT OF ITS OWN.  A PIECE OF PLACE HOLDS WHOLE REGIONS, OR
C  HALF OF ONE OF THE POWERS.
C---------------------------------------------------------------------
      INTEGER PL01(4,13), PL02(4,13), PL03(4,15), PL04(4,15),
     *        PL05(4,14), PL06(4,14), PL07(4,16), PL08(4,17),
     *        PL09(4,14), PL10(4,17), PL11(4,17), PL12(4,17),
     *        PL13(4,18), PL14(4,5), TH01(5,16), TH02(5,16), TH03(5,16),
     *        TH04(5,16), TH05(5,16), TH06(5,16), TH07(5,16),
     *        TH08(5,16), TH09(5,16), TH10(5,13)
      EQUIVALENCE (PL01, PLACE(1,1)), (PL02, PLACE(1,14)),
     *            (PL03, PLACE(1,27)), (PL04, PLACE(1,42)),
     *            (PL05, PLACE(1,57)), (PL06, PLACE(1,71)),
     *            (PL07, PLACE(1,85)), (PL08, PLACE(1,101)),
     *            (PL09, PLACE(1,118)), (PL10, PLACE(1,132)),
     *            (PL11, PLACE(1,149)), (PL12, PLACE(1,166)),
     *            (PL13, PLACE(1,183)), (PL14, PLACE(1,201)),
     *            (TH01, THEATR(1,1)), (TH02, THEATR(1,17)),
     *            (TH03, THEATR(1,33)), (TH04, THEATR(1,49)),
     *            (TH05, THEATR(1,65)), (TH06, THEATR(1,81)),
     *            (TH07, THEATR(1,97)), (TH08, THEATR(1,113)),
     *            (TH09, THEATR(1,129)), (TH10, THEATR(1,145))
C
C  THE REGIONS, IN THE ORDER OF THEIR CODES (WOPRTB.INC):  THE NAME A
C  WAR'S WINNER WOULD HAVE IN THE WINNER COLUMN.
      DATA REGION /
     *   'UNITED STATES', 'SOVIET UNION', 'SOVIET ASIA',
     *   'CHINA', 'JAPAN AND KOREA', 'WESTERN EUROPE',
     *   'EASTERN EUROPE', 'LEVANT', 'PERSIAN GULF',
     *   'INDIA', 'PAKISTAN', 'SOUTHERN EUROPE',
     *   'NORTH AFRICA', 'SOUTH CHINA SEA', 'SOUTHEAST ASIA',
     *   'BAY OF BENGAL', 'CARIBBEAN', 'GULF STATES',
     *   'MEXICO', 'ANDES', 'BRAZIL',
     *   'RIVER PLATE', 'CANADA', 'PACIFIC',
     *   'NORTH ATLANTIC', 'SOVIET NORTH', 'SOVIET SOUTH',
     *   'BRITISH ISLES', 'SCANDINAVIA', 'BALKANS',
     *   'ASIA MINOR', 'CENTRAL AFRICA', 'EAST AFRICA',
     *   'SOUTHERN AFRICA', 'AUSTRALIA' /
C
C           REGION    LON   LAT  KIND
      DATA PL01 /
C  THE UNITED STATES.  THE MISSILE WINGS OF THE PLAINS, AND THE CITIES.
C                                           1  WASHINGTON
     *     RUS,     -770,  389,  KCITY,
C                                           2  MALMSTROM
     *     RUS,    -1112,  475,  KBOTH,
C                                           3  NEW YORK
     *     RUS,     -740,  407,  KCITY,
C                                           4  MINOT
     *     RUS,    -1014,  484,  KBOTH,
C                                           5  CHICAGO
     *     RUS,     -876,  419,  KCITY,
C                                           6  GRAND FORKS
     *     RUS,     -974,  480,  KBOTH,
C                                           7  LOS ANGELES
     *     RUS,    -1182,  341,  KCITY,
C                                           8  ELLSWORTH
     *     RUS,    -1031,  441,  KBOTH,
C                                           9  SAN FRANCISCO
     *     RUS,    -1224,  378,  KCITY,
C                                          10  WARREN
     *     RUS,    -1049,  411,  KBOTH,
C                                          11  SEATTLE
     *     RUS,    -1223,  476,  KCITY,
C                                          12  WHITEMAN
     *     RUS,     -935,  387,  KBOTH,
C                                          13  HOUSTON
     *     RUS,     -954,  298,  KCITY /
C
C           REGION    LON   LAT  KIND
      DATA PL02 /
C  UNITED STATES, CONTINUED.
C                                          14  MCCONNELL
     *     RUS,     -973,  376,  KBOTH,
C                                          15  DETROIT
     *     RUS,     -830,  423,  KCITY,
C                                          16  LITTLE ROCK
     *     RUS,     -922,  349,  KBOTH,
C                                          17  BOSTON
     *     RUS,     -711,  424,  KCITY,
C                                          18  DAVIS-MONTHAN
     *     RUS,    -1109,  322,  KBOTH,
C                                          19  DENVER
     *     RUS,    -1050,  397,  KCITY,
C                                          20  WARREN, THE SECOND FIELD
     *     RUS,    -1036,  415,  KBOTH,
C                                          21  MIAMI
     *     RUS,     -802,  258,  KCITY,
C                                          22  DALLAS
     *     RUS,     -968,  328,  KCITY,
C                                          23  LAS VEGAS
     *     RUS,    -1151,  362,  KCITY,
C                                          24  ST LOUIS
     *     RUS,     -902,  386,  KCITY,
C                                          25  SAN DIEGO
     *     RUS,    -1172,  327,  KCITY,
C                                          26  NORFOLK
     *     RUS,     -763,  369,  KCITY /
C
C           REGION    LON   LAT  KIND
      DATA PL03 /
C  THE SOVIET UNION.  THE ROCKET DIVISIONS, THE BOATS ON STATION OFF
C  BOTH AMERICAN COASTS, AND THE CITIES.
C                                          27  MOSCOW
     *     RSU,      376,  558,  KCITY,
C                                          28  KOZELSK
     *     RSU,      358,  540,  KBOTH,
C                                          29  A BOAT OFF WASHINGTON
     *     RSU,    -1295,  475,  KBOAT,
C                                          30  LENINGRAD
     *     RSU,      303,  599,  KCITY,
C                                          31  TATISHCHEVO
     *     RSU,      456,  517,  KBOTH,
C                                          32  A BOAT OFF CAPE COD
     *     RSU,     -665,  415,  KBOAT,
C                                          33  KIEV
     *     RSU,      305,  505,  KCITY,
C                                          34  DOMBAROVSKY
     *     RSU,      598,  510,  KBOTH,
C                                          35  SVERDLOVSK
     *     RSU,      606,  568,  KCITY,
C                                          36  KARTALY
     *     RSU,      606,  531,  KBOTH,
C                                          37  A BOAT OFF CALIFORNIA
     *     RSU,    -1280,  402,  KBOAT,
C                                          38  NOVOSIBIRSK
     *     RSU,      829,  550,  KCITY,
C                                          39  YOSHKAR-OLA
     *     RSU,      479,  566,  KBOTH,
C                                          40  A BOAT OFF HATTERAS
     *     RSU,     -705,  356,  KBOAT,
C                                          41  VLADIVOSTOK
     *     RSU,     1319,  431,  KCITY /
C
C           REGION    LON   LAT  KIND
      DATA PL04 /
C  SOVIET UNION, CONTINUED.
C                                          42  PLESETSK
     *     RSU,      406,  629,  KBOTH,
C                                          43  MINSK
     *     RSU,      276,  539,  KCITY,
C                                          44  PERVOMAYSK
     *     RSU,      309,  481,  KBOTH,
C                                          45  A BOAT OFF LOS ANGELES
     *     RSU,    -1245,  342,  KBOAT,
C                                          46  GORKY
     *     RSU,      440,  563,  KCITY,
C                                          47  TYURATAM
     *     RSU,      633,  460,  KBOTH,
C                                          48  A BOAT OFF FLORIDA
     *     RSU,     -765,  284,  KBOAT,
C                                          49  MURMANSK
     *     RSU,      331,  690,  KCITY,
C                                          50  ALEYSK
     *     RSU,      828,  525,  KBOTH,
C                                          51  BAKU
     *     RSU,      499,  404,  KCITY,
C                                          52  UZHUR
     *     RSU,      898,  553,  KBOTH,
C                                          53  KUYBYSHEV
     *     RSU,      501,  532,  KCITY,
C                                          54  TASHKENT
     *     RSU,      692,  413,  KCITY,
C                                          55  IRKUTSK
     *     RSU,     1043,  523,  KCITY,
C                                          56  KHABAROVSK
     *     RSU,     1351,  485,  KCITY /
C
C           REGION    LON   LAT  KIND
      DATA PL05 /
C  SOVIET ASIA.  THE DIVISIONS EAST OF THE URALS AND THE CITIES THEY
C  COVER.
C                                          57  NOVOSIBIRSK
     *     RSIB,     829,  550,  KCITY,
C                                          58  ALEYSK
     *     RSIB,     828,  525,  KBOTH,
C                                          59  VLADIVOSTOK
     *     RSIB,    1319,  431,  KCITY,
C                                          60  UZHUR
     *     RSIB,     898,  553,  KBOTH,
C                                          61  IRKUTSK
     *     RSIB,    1043,  523,  KCITY,
C                                          62  DROVYANAYA
     *     RSIB,    1130,  519,  KBOTH,
C                                          63  KHABAROVSK
     *     RSIB,    1351,  485,  KCITY,
C                                          64  SVOBODNY
     *     RSIB,    1281,  514,  KBOTH,
C  CHINA.
C                                          65  PEKING
     *     RCHINA,  1164,  399,  KBOTH,
C                                          66  SHANGHAI
     *     RCHINA,  1215,  312,  KBOTH,
C                                          67  SHENYANG
     *     RCHINA,  1234,  418,  KBOTH,
C                                          68  CANTON
     *     RCHINA,  1133,  231,  KBOTH,
C                                          69  CHENGTU
     *     RCHINA,  1041,  307,  KBOTH,
C                                          70  HARBIN
     *     RCHINA,  1266,  458,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL06 /
C  JAPAN AND KOREA.
C                                          71  TOKYO
     *     RJAPAN,  1397,  357,  KBOTH,
C                                          72  SEOUL
     *     RJAPAN,  1270,  376,  KBOTH,
C                                          73  OSAKA
     *     RJAPAN,  1355,  347,  KBOTH,
C                                          74  PYONGYANG
     *     RJAPAN,  1258,  390,  KBOTH,
C                                          75  SAPPORO
     *     RJAPAN,  1414,  431,  KBOTH,
C                                          76  FUKUOKA
     *     RJAPAN,  1304,  336,  KBOTH,
C  WESTERN EUROPE.
C                                          77  LONDON
     *     RNATO,     -1,  515,  KBOTH,
C                                          78  PARIS
     *     RNATO,     23,  489,  KBOTH,
C                                          79  BRUSSELS
     *     RNATO,     44,  508,  KBOTH,
C                                          80  HAMBURG
     *     RNATO,     99,  536,  KBOTH,
C                                          81  FRANKFURT
     *     RNATO,     87,  501,  KBOTH,
C                                          82  AMSTERDAM
     *     RNATO,     49,  524,  KBOTH,
C                                          83  MUNICH
     *     RNATO,    116,  481,  KBOTH,
C                                          84  MILAN
     *     RNATO,     92,  455,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL07 /
C  EASTERN EUROPE.
C                                          85  BERLIN
     *     RPACT,    134,  525,  KBOTH,
C                                          86  WARSAW
     *     RPACT,    210,  522,  KBOTH,
C                                          87  PRAGUE
     *     RPACT,    144,  501,  KBOTH,
C                                          88  BUDAPEST
     *     RPACT,    190,  475,  KBOTH,
C                                          89  MINSK
     *     RPACT,    276,  539,  KBOTH,
C                                          90  KIEV
     *     RPACT,    305,  505,  KBOTH,
C                                          91  CRACOW
     *     RPACT,    199,  501,  KBOTH,
C                                          92  DANZIG
     *     RPACT,    186,  544,  KBOTH,
C  LEVANT.
C                                          93  JERUSALEM
     *     RLEVNT,   352,  318,  KBOTH,
C                                          94  DAMASCUS
     *     RLEVNT,   363,  335,  KBOTH,
C                                          95  CAIRO
     *     RLEVNT,   312,  300,  KBOTH,
C                                          96  JIDDA
     *     RLEVNT,   392,  215,  KBOTH,
C  PERSIAN GULF.
C                                          97  BAGHDAD
     *     RGULF,    444,  333,  KBOTH,
C                                          98  TEHRAN
     *     RGULF,    514,  357,  KBOTH,
C                                          99  RIYADH
     *     RGULF,    467,  247,  KBOTH,
C                                         100  DUBAI
     *     RGULF,    553,  253,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL08 /
C  INDIA.
C                                         101  DELHI
     *     RINDIA,   772,  286,  KBOTH,
C                                         102  BOMBAY
     *     RINDIA,   729,  191,  KBOTH,
C                                         103  CALCUTTA
     *     RINDIA,   884,  226,  KBOTH,
C                                         104  MADRAS
     *     RINDIA,   803,  131,  KBOTH,
C  PAKISTAN.
C                                         105  KARACHI
     *     RPAKIS,   670,  249,  KBOTH,
C                                         106  LAHORE
     *     RPAKIS,   743,  315,  KBOTH,
C  SOUTHERN EUROPE.
C                                         107  ROME
     *     RSEUR,    125,  419,  KBOTH,
C                                         108  MADRID
     *     RSEUR,    -37,  404,  KBOTH,
C                                         109  ATHENS
     *     RSEUR,    237,  380,  KBOTH,
C                                         110  BARCELONA
     *     RSEUR,     22,  414,  KBOTH,
C                                         111  NAPLES
     *     RSEUR,    143,  408,  KBOTH,
C                                         112  MARSEILLE
     *     RSEUR,     54,  433,  KBOTH,
C                                         113  LISBON
     *     RSEUR,    -91,  387,  KBOTH,
C  NORTH AFRICA.
C                                         114  ALGIERS
     *     RNAFR,     31,  367,  KBOTH,
C                                         115  TRIPOLI
     *     RNAFR,    132,  329,  KBOTH,
C                                         116  TUNIS
     *     RNAFR,    102,  368,  KBOTH,
C                                         117  CASABLANCA
     *     RNAFR,    -76,  336,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL09 /
C  SOUTH CHINA SEA.
C                                         118  HONG KONG
     *     RSCSEA,  1142,  223,  KBOTH,
C                                         119  TAIPEI
     *     RSCSEA,  1215,  250,  KBOTH,
C                                         120  HANOI
     *     RSCSEA,  1058,  210,  KBOTH,
C                                         121  MANILA
     *     RSCSEA,  1210,  146,  KBOTH,
C  SOUTHEAST ASIA.
C                                         122  BANGKOK
     *     RSEASI,  1005,  138,  KBOTH,
C                                         123  SAIGON
     *     RSEASI,  1067,  108,  KBOTH,
C                                         124  SINGAPORE
     *     RSEASI,  1038,   13,  KBOTH,
C                                         125  JAKARTA
     *     RSEASI,  1068,  -62,  KBOTH,
C  BAY OF BENGAL.
C                                         126  DACCA
     *     RBENGL,   904,  237,  KBOTH,
C                                         127  RANGOON
     *     RBENGL,   962,  168,  KBOTH,
C  CARIBBEAN.
C                                         128  HAVANA
     *     RCARIB,  -824,  231,  KBOTH,
C                                         129  PANAMA
     *     RCARIB,  -795,   90,  KBOTH,
C                                         130  CARACAS
     *     RCARIB,  -669,  105,  KBOTH,
C                                         131  GUATEMALA
     *     RCARIB,  -905,  146,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL10 /
C  GULF STATES.
C                                         132  MIAMI
     *     RGULFS,  -802,  258,  KBOTH,
C                                         133  HOUSTON
     *     RGULFS,  -954,  298,  KBOTH,
C                                         134  NEW ORLEANS
     *     RGULFS,  -901,  300,  KBOTH,
C                                         135  DALLAS
     *     RGULFS,  -968,  328,  KBOTH,
C                                         136  ATLANTA
     *     RGULFS,  -844,  337,  KBOTH,
C  MEXICO.
C                                         137  MEXICO CITY
     *     RMEXIC,  -991,  194,  KBOTH,
C                                         138  GUADALAJARA
     *     RMEXIC, -1033,  207,  KBOTH,
C                                         139  MONTERREY
     *     RMEXIC, -1003,  257,  KBOTH,
C  ANDES.
C                                         140  BOGOTA
     *     RANDES,  -741,   47,  KBOTH,
C                                         141  LIMA
     *     RANDES,  -770, -120,  KBOTH,
C                                         142  QUITO
     *     RANDES,  -785,   -2,  KBOTH,
C                                         143  LA PAZ
     *     RANDES,  -681, -165,  KBOTH,
C  BRAZIL.
C                                         144  SAO PAULO
     *     RBRAZL,  -466, -235,  KBOTH,
C                                         145  RIO DE JANEIRO
     *     RBRAZL,  -432, -229,  KBOTH,
C                                         146  BRASILIA
     *     RBRAZL,  -479, -158,  KBOTH,
C                                         147  RECIFE
     *     RBRAZL,  -349,  -81,  KBOTH,
C                                         148  BAHIA
     *     RBRAZL,  -385, -129,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL11 /
C  RIVER PLATE.
C                                         149  BUENOS AIRES
     *     RPLATE,  -584, -346,  KBOTH,
C                                         150  SANTIAGO
     *     RPLATE,  -707, -335,  KBOTH,
C                                         151  MONTEVIDEO
     *     RPLATE,  -562, -349,  KBOTH,
C  CANADA.
C                                         152  OTTAWA
     *     RCANAD,  -757,  454,  KBOTH,
C                                         153  TORONTO
     *     RCANAD,  -794,  437,  KBOTH,
C                                         154  MONTREAL
     *     RCANAD,  -736,  455,  KBOTH,
C                                         155  VANCOUVER
     *     RCANAD, -1231,  493,  KBOTH,
C                                         156  WINNIPEG
     *     RCANAD,  -971,  499,  KBOTH,
C                                         157  EDMONTON
     *     RCANAD, -1135,  535,  KBOTH,
C  PACIFIC.
C                                         158  HONOLULU
     *     RPACIF, -1579,  213,  KBOTH,
C                                         159  GUAM
     *     RPACIF,  1448,  135,  KBOTH,
C                                         160  ANCHORAGE
     *     RPACIF, -1499,  612,  KBOTH,
C                                         161  FAIRBANKS
     *     RPACIF, -1477,  648,  KBOTH,
C  NORTH ATLANTIC.
C                                         162  REYKJAVIK
     *     RNATL,   -219,  641,  KBOTH,
C                                         163  HALIFAX
     *     RNATL,   -636,  446,  KBOTH,
C                                         164  NORFOLK
     *     RNATL,   -763,  369,  KBOTH,
C                                         165  BERGEN
     *     RNATL,     53,  604,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL12 /
C  SOVIET NORTH.
C                                         166  MURMANSK
     *     RSNRTH,   331,  690,  KBOTH,
C                                         167  ARKHANGELSK
     *     RSNRTH,   405,  645,  KBOTH,
C                                         168  LENINGRAD
     *     RSNRTH,   303,  599,  KBOTH,
C                                         169  PLESETSK
     *     RSNRTH,   406,  629,  KBOTH,
C  SOVIET SOUTH.
C                                         170  SEVASTOPOL
     *     RSSOTH,   335,  446,  KBOTH,
C                                         171  ROSTOV
     *     RSSOTH,   397,  472,  KBOTH,
C                                         172  TBILISI
     *     RSSOTH,   448,  417,  KBOTH,
C                                         173  BAKU
     *     RSSOTH,   499,  404,  KBOTH,
C  BRITISH ISLES.
C                                         174  BIRMINGHAM
     *     RBRIT,    -19,  525,  KBOTH,
C                                         175  MANCHESTER
     *     RBRIT,    -22,  535,  KBOTH,
C                                         176  GLASGOW
     *     RBRIT,    -42,  559,  KBOTH,
C                                         177  EDINBURGH
     *     RBRIT,    -32,  559,  KBOTH,
C                                         178  DUBLIN
     *     RBRIT,    -63,  533,  KBOTH,
C  SCANDINAVIA.
C                                         179  OSLO
     *     RSCAND,   107,  599,  KBOTH,
C                                         180  STOCKHOLM
     *     RSCAND,   181,  593,  KBOTH,
C                                         181  COPENHAGEN
     *     RSCAND,   126,  557,  KBOTH,
C                                         182  HELSINKI
     *     RSCAND,   249,  602,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL13 /
C  BALKANS.
C                                         183  BELGRADE
     *     RBALKN,   205,  448,  KBOTH,
C                                         184  SOFIA
     *     RBALKN,   233,  427,  KBOTH,
C                                         185  BUCHAREST
     *     RBALKN,   261,  444,  KBOTH,
C                                         186  ZAGREB
     *     RBALKN,   159,  458,  KBOTH,
C                                         187  SARAJEVO
     *     RBALKN,   184,  439,  KBOTH,
C  ASIA MINOR.
C                                         188  ISTANBUL
     *     RTURKY,   289,  410,  KBOTH,
C                                         189  ANKARA
     *     RTURKY,   329,  399,  KBOTH,
C  CENTRAL AFRICA.
C                                         190  KINSHASA
     *     RCAFR,    153,  -43,  KBOTH,
C                                         191  LAGOS
     *     RCAFR,     34,   65,  KBOTH,
C                                         192  LUANDA
     *     RCAFR,    132,  -88,  KBOTH,
C                                         193  DAKAR
     *     RCAFR,   -174,  147,  KBOTH,
C  EAST AFRICA.
C                                         194  KHARTOUM
     *     REAFR,    325,  156,  KBOTH,
C                                         195  ADDIS ABABA
     *     REAFR,    387,   90,  KBOTH,
C                                         196  NAIROBI
     *     REAFR,    368,  -13,  KBOTH,
C  SOUTHERN AFRICA.
C                                         197  JOHANNESBURG
     *     RSAFR,    280, -262,  KBOTH,
C                                         198  CAPE TOWN
     *     RSAFR,    184, -339,  KBOTH,
C                                         199  MAPUTO
     *     RSAFR,    326, -259,  KBOTH,
C                                         200  TANANARIVE
     *     RSAFR,    475, -189,  KBOTH /
C
C           REGION    LON   LAT  KIND
      DATA PL14 /
C  AUSTRALIA.
C                                         201  SYDNEY
     *     RAUSTR,  1512, -339,  KBOTH,
C                                         202  MELBOURNE
     *     RAUSTR,  1449, -378,  KBOTH,
C                                         203  PERTH
     *     RAUSTR,  1159, -319,  KBOTH,
C                                         204  BRISBANE
     *     RAUSTR,  1530, -275,  KBOTH,
C                                         205  AUCKLAND
     *     RAUSTR,  1748, -369,  KBOTH /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH01 /
C                                           1  USSR FIRST STRIKE
     *     RSU,    RUS,      24,  14,    24,
C                                           2  U.S. FIRST STRIKE
     *     RUS,    RSU,      24,  14,    24,
C                                           3  NATO / WARSAW PACT
     *     RNATO,  RPACT,     8,   8,     4,
C                                           4  FAR EAST STRATEGY
     *     RCHINA, RJAPAN,    8,   8,     4,
C                                           5  US USSR ESCALATION
     *     RUS,    RSU,      18,  18,     6,
C                                           6  MIDDLE EAST WAR
     *     RLEVNT, RGULF,     8,   8,     4,
C                                           7  USSR CHINA ATTACK
     *     RSIB,   RCHINA,    8,   8,     4,
C                                           8  INDIA PAKISTAN WAR
     *     RINDIA, RPAKIS,    8,   8,     4,
C                                           9  MEDITERRANEAN WAR
     *     RSEUR,  RNAFR,     8,   8,     4,
C                                          10  HONGKONG VARIANT
     *     RSCSEA, RCHINA,    8,   8,     4,
C                                          11  SEATO DECAPITATING
     *     RSEASI, RCHINA,    8,   8,     8,
C                                          12  CUBAN PROVOCATION
     *     RCARIB, RGULFS,    8,   8,     4,
C                                          13  INADVERTENT INCIDENT
     *     RUS,    RSU,      18,  18,     6,
C                                          14  U.S. DOMESTIC
     *     RUS,    RSU,      18,  18,     6,
C                                          15  ATLANTIC HEAVY
     *     RNATL,  RSNRTH,   12,  12,     4,
C                                          16  CUBAN PARAMILITARY
     *     RCARIB, RGULFS,    8,   8,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH02 /
C                                          17  NICARAGUAN PREEMPTIVE
     *     RCARIB, RMEXIC,    8,   8,     8,
C                                          18  PACIFIC TERRITORIAL
     *     RPACIF, RSIB,      8,   8,     4,
C                                          19  BURMESE THEATERWIOE
     *     RBENGL, RSEASI,   12,  12,     4,
C                                          20  TURKISH DECOY
     *     RTURKY, RSSOTH,    8,   8,     4,
C                                          21  NATO ALERT
     *     RNATO,  RPACT,     8,   8,     4,
C                                          22  ARGENTINA ESCALATION
     *     RPLATE, RBRAZL,    8,   8,     4,
C                                          23  ICELAND MAXIMUM
     *     RNATL,  RSNRTH,   12,  12,     4,
C                                          24  ARABIAN THEATERWIDE
     *     RGULF,  RLEVNT,   12,  12,     4,
C                                          25  U.S. SUBVERSION
     *     RUS,    RSU,      18,  18,     6,
C                                          26  AUSTRAILIAN MANEUVER
     *     RAUSTR, RSEASI,    8,   8,     4,
C                                          27  ARABIAN DIVERSION
     *     RGULF,  RLEVNT,    8,   8,     4,
C                                          28  NATO LIMITED
     *     RNATO,  RPACT,     6,   6,     4,
C                                          29  SUDAN SURPRISE
     *     REAFR,  RNAFR,     8,   8,     8,
C                                          30  NATO TERRITORIAL
     *     RNATO,  RPACT,     8,   8,     4,
C                                          31  ZAIRE ALLIANCE
     *     RCAFR,  RSAFR,     8,   8,     4,
C                                          32  ICELANDIC INCIDENT
     *     RNATL,  RSNRTH,    8,   8,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH03 /
C                                          33  ENGLISH ESCALATION
     *     RBRIT,  RPACT,     8,   8,     4,
C                                          34  ZAIRE CAMPAIGN
     *     RCAFR,  RSAFR,     8,   8,     4,
C                                          35  EASTERN PARAMILITARY
     *     RPACT,  RNATO,     8,   8,     4,
C                                          36  MIDDLE EAST HEAVY
     *     RLEVNT, RGULF,    12,  12,     4,
C                                          37  MEXICAN TAKEOVER
     *     RMEXIC, RGULFS,    8,   8,     4,
C                                          38  CHAD ALERT
     *     RCAFR,  RNAFR,     8,   8,     4,
C                                          39  SAUDI MANEUVER
     *     RGULF,  RLEVNT,    8,   8,     4,
C                                          40  AFRICAN TERRITORIAL
     *     RCAFR,  RSAFR,     8,   8,     4,
C                                          41  ETHIOPIAN ESCALATION
     *     REAFR,  RLEVNT,    8,   8,     4,
C                                          42  CANADIAN INCIDENT
     *     RCANAD, RSNRTH,    8,   8,     4,
C                                          43  TURKISH HEAVY
     *     RTURKY, RSSOTH,   12,  12,     4,
C                                          44  NATO INCURSION
     *     RNATO,  RPACT,     8,   8,     4,
C                                          45  U.S. DEFENCE
     *     RSU,    RUS,      18,  18,     6,
C                                          46  CAMBODIAN HEAVY
     *     RSEASI, RSCSEA,   12,  12,     4,
C                                          47  PACT MEDIAN
     *     RPACT,  RNATO,     8,   8,     4,
C                                          48  ARCTIC MINIMAL
     *     RSNRTH, RNATL,     6,   6,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH04 /
C                                          49  MEXICAN DOMESTIC
     *     RMEXIC, RGULFS,    8,   8,     4,
C                                          50  TAIWAN THEATERWIDE
     *     RSCSEA, RCHINA,   12,  12,     4,
C                                          51  PACIFIC MANEUVER
     *     RPACIF, RSIB,      8,   8,     4,
C                                          52  PORTUGAL REVOLUTION
     *     RSEUR,  RNAFR,     8,   8,     4,
C                                          53  ALBANIAN DECOY
     *     RBALKN, RSEUR,     8,   8,     4,
C                                          54  PALISTANIAN LOCAL
     *     RLEVNT, RGULF,     6,   6,     4,
C                                          55  MOROCCAN MINIMAL
     *     RNAFR,  RSEUR,     6,   6,     4,
C                                          56  BULGARIAN DIVERSION
     *     RBALKN, RTURKY,    8,   8,     4,
C                                          57  CZECH OPTION
     *     RPACT,  RNATO,     8,   8,     4,
C                                          58  FRENCH ALLIANCE
     *     RNATO,  RPACT,     8,   8,     4,
C                                          59  ARABIAN CLANDESTINE
     *     RGULF,  RLEVNT,    8,   8,     4,
C                                          60  GABON REBELLION
     *     RCAFR,  REAFR,     8,   8,     4,
C                                          61  NORTHERN MAXIMUM
     *     RSCAND, RSNRTH,   12,  12,     4,
C                                          62  ALGERIAN SURPRISE
     *     RNAFR,  RSEUR,     8,   8,     8,
C                                          63  WELSH PARAMILITARY
     *     RBRIT,  RPACT,     8,   8,     4,
C                                          64  SEATO TAKEOVER
     *     RSEASI, RCHINA,    8,   8,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH05 /
C                                          65  HAWAIIAN ESCALATION
     *     RPACIF, RJAPAN,    8,   8,     4,
C                                          66  IRANIAN MANEUVER
     *     RGULF,  RSSOTH,    8,   8,     4,
C                                          67  NATO CONTAINMENT
     *     RNATO,  RPACT,     8,   8,     4,
C                                          68  SWISS INCIDENT
     *     RNATO,  RPACT,     8,   8,     4,
C                                          69  CUBAN MINIMAL
     *     RCARIB, RGULFS,    6,   6,     4,
C                                          70  CHAD ALERT
     *     RCAFR,  RNAFR,     8,   8,     4,
C                                          71  ICELAND ESCALATION
     *     RNATL,  RSNRTH,    8,   8,     4,
C                                          72  VIETNAMESE RETALIATION
     *     RSCSEA, RSEASI,    8,   8,     4,
C                                          73  SYRIAN PROVOCATION
     *     RLEVNT, RGULF,     8,   8,     4,
C                                          74  LIBYAN LOCAL
     *     RNAFR,  RSEUR,     6,   6,     4,
C                                          75  GABON TAKEOVER
     *     RCAFR,  REAFR,     8,   8,     4,
C                                          76  ROMAINIAN WAR
     *     RBALKN, RSSOTH,    8,   8,     4,
C                                          77  MIDDLE EAST OFFENSIVE
     *     RLEVNT, RGULF,     8,   8,     4,
C                                          78  DENMARK MASSIVE
     *     RSCAND, RPACT,    12,  12,     4,
C                                          79  CHILE CONFRONTATION
     *     RPLATE, RANDES,    8,   8,     4,
C                                          80  S.AFRICAN SUBVERSION
     *     RSAFR,  RCAFR,     8,   8,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH06 /
C                                          81  USSR ALERT
     *     RSU,    RUS,      18,  18,     6,
C                                          82  NICARAGUAN THRUST
     *     RCARIB, RMEXIC,    8,   8,     8,
C                                          83  GREENLAND DOMESTIC
     *     RNATL,  RSNRTH,    8,   8,     4,
C                                          84  ICELAND HEAVY
     *     RNATL,  RSNRTH,   12,  12,     4,
C                                          85  KENYA OPTION
     *     REAFR,  RCAFR,     8,   8,     4,
C                                          86  PACIFIC DEFENSE
     *     RPACIF, RSIB,      8,   8,     4,
C                                          87  UGANDA MAXIMUM
     *     REAFR,  RCAFR,    12,  12,     4,
C                                          88  THAI SUBVERSION
     *     RSEASI, RBENGL,    8,   8,     4,
C                                          89  ROMAINIAN STRIKE
     *     RBALKN, RSSOTH,    8,   8,     8,
C                                          90  PAKISTAN SOVEREIGNTY
     *     RPAKIS, RINDIA,    8,   8,     4,
C                                          91  AFGHAN MISDIRECTION
     *     RSIB,   RPAKIS,    8,   8,     4,
C                                          92  THAI VARIATION
     *     RSEASI, RBENGL,    8,   8,     4,
C                                          93  NORTHERN TERRITORIAL
     *     RSCAND, RSNRTH,    8,   8,     4,
C                                          94  POLISH PARAMILITARY
     *     RPACT,  RNATO,     8,   8,     4,
C                                          95  S.AFRICAN OFFENSIVE
     *     RSAFR,  RCAFR,     8,   8,     4,
C                                          96  PANAMA MISDIRECTION
     *     RCARIB, RANDES,    8,   8,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH07 /
C                                          97  SCANDINAVIAN DOMESTIC
     *     RSCAND, RSNRTH,    8,   8,     4,
C                                          98  JORDAN PREEMPTIVE
     *     RLEVNT, RGULF,     8,   8,     8,
C                                          99  ENGLISH THRUST
     *     RBRIT,  RPACT,     8,   8,     8,
C                                         100  BRUMESE MANEUVER
     *     RBENGL, RSEASI,    8,   8,     4,
C                                         101  SPAIN COUNTER
     *     RSEUR,  RNAFR,     8,   8,     4,
C                                         102  ARABIAN OFFENSIVE
     *     RGULF,  RLEVNT,    8,   8,     4,
C                                         103  CHAD INTERDICTION
     *     RCAFR,  RNAFR,     8,   8,     4,
C                                         104  TAIWAN MISDIRECTION
     *     RSCSEA, RCHINA,    8,   8,     4,
C                                         105  BANGLADESH THEATERWIDE
     *     RBENGL, RINDIA,   12,  12,     4,
C                                         106  ETHIOPIAN LOCAL
     *     REAFR,  RLEVNT,    6,   6,     4,
C                                         107  ITALIAN TAKEOVER
     *     RSEUR,  RBALKN,    8,   8,     4,
C                                         108  VIETNAMESE INCIDENT
     *     RSCSEA, RSEASI,    8,   8,     4,
C                                         109  ENGLISH PREEMPTIVE
     *     RBRIT,  RPACT,     8,   8,     8,
C                                         110  DENMARK ALTERNATE
     *     RSCAND, RPACT,     8,   8,     4,
C                                         111  THAI CONFRONTATION
     *     RSEASI, RBENGL,    8,   8,     4,
C                                         112  TAIWAN SURPRISE
     *     RSCSEA, RCHINA,    8,   8,     8 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH08 /
C                                         113  BRAZILIAN STRIKE
     *     RBRAZL, RPLATE,    8,   8,     8,
C                                         114  VENEZUELA SUDDEN
     *     RANDES, RCARIB,    8,   8,     8,
C                                         115  MAYLASIAN ALERT
     *     RSEASI, RSCSEA,    8,   8,     4,
C                                         116  ISREAL DISCRETIONARY
     *     RLEVNT, RNAFR,     8,   8,     4,
C                                         117  LIBYAN ACTION
     *     RNAFR,  RSEUR,     8,   8,     4,
C                                         118  PALISTANIAN TACTIAL
     *     RLEVNT, RGULF,     8,   8,     4,
C                                         119  NATO ALTERNATE
     *     RNATO,  RPACT,     8,   8,     4,
C                                         120  CYPRESS MANEUVER
     *     RTURKY, RLEVNT,    8,   8,     4,
C                                         121  EGYPT MISDIRECTION
     *     RLEVNT, RNAFR,     8,   8,     4,
C                                         122  BANGLADESH THRUST
     *     RBENGL, RINDIA,    8,   8,     8,
C                                         123  KENYA DEFENCE
     *     REAFR,  RCAFR,     8,   8,     4,
C                                         124  BANGLADESH CONTAINMENT
     *     RBENGL, RINDIA,    8,   8,     4,
C                                         125  VIETNAMESE STRIKE
     *     RSCSEA, RSEASI,    8,   8,     8,
C                                         126  ALBANIAN CONTAINMENT
     *     RBALKN, RSEUR,     8,   8,     4,
C                                         127  GABON SURPRISE
     *     RCAFR,  REAFR,     8,   8,     8,
C                                         128  IRAQ SOVEREIGNTY
     *     RGULF,  RLEVNT,    8,   8,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH09 /
C                                         129  VIETNAMESE SUDDEN
     *     RSCSEA, RSEASI,    8,   8,     8,
C                                         130  LEBANON INTERDICTION
     *     RLEVNT, RTURKY,    8,   8,     4,
C                                         131  TAIWAN DOMESTIC
     *     RSCSEA, RCHINA,    8,   8,     4,
C                                         132  ALGERIAN SOVEREIGNTY
     *     RNAFR,  RSEUR,     8,   8,     4,
C                                         133  ARABIAN STRIKE
     *     RGULF,  RLEVNT,    8,   8,     8,
C                                         134  ATLANTIC SUDDEN
     *     RNATL,  RSNRTH,    8,   8,     8,
C                                         135  MONGOLIAN THRUST
     *     RCHINA, RSIB,      8,   8,     8,
C                                         136  POLISH DECOY
     *     RPACT,  RNATO,     8,   8,     4,
C                                         137  ALASKAN DISCRETIONARY
     *     RSIB,   RPACIF,    8,   8,     4,
C                                         138  CANADIAN THRUST
     *     RCANAD, RSNRTH,    8,   8,     8,
C                                         139  ARABIAN LIGHT
     *     RGULF,  RLEVNT,    6,   6,     4,
C                                         140  S.AFRICAN DOMESTIC
     *     RSAFR,  RCAFR,     8,   8,     4,
C                                         141  TUNISIAN INCIDENT
     *     RNAFR,  RSEUR,     8,   8,     4,
C                                         142  MAYLASIAN MANEUVER
     *     RSEASI, RSCSEA,    8,   8,     4,
C                                         143  JAMAICA DECOY
     *     RCARIB, RGULFS,    8,   8,     4,
C                                         144  MAYLASIAN MINIMAL
     *     RSEASI, RSCSEA,    6,   6,     4 /
C
C           FIRST   ANSWERS  WARHEADS  SALVO
      DATA TH10 /
C                                         145  RUSSIAN SOVEREIGNTY
     *     RSU,    RUS,      18,  18,     6,
C                                         146  CHAD OPTION
     *     RCAFR,  RNAFR,     8,   8,     4,
C                                         147  BANGLADESH WAR
     *     RBENGL, RINDIA,    8,   8,     4,
C                                         148  BURMESE CONTAINMENT
     *     RBENGL, RSEASI,    8,   8,     4,
C                                         149  ASIAN THEATERWIDE
     *     RCHINA, RJAPAN,   12,  12,     4,
C                                         150  BULGARIAN CLANDESTINE
     *     RBALKN, RTURKY,    8,   8,     4,
C                                         151  GREENLAND INCURSION
     *     RNATL,  RSNRTH,    8,   8,     4,
C                                         152  EGYPT SURGICAL
     *     RLEVNT, RNAFR,     8,   8,     8,
C                                         153  CZECH HEAVY
     *     RPACT,  RNATO,    12,  12,     4,
C                                         154  TAIWAN CONFRONTATION
     *     RSCSEA, RCHINA,    8,   8,     4,
C                                         155  GREENLAND MAXIMUM
     *     RNATL,  RSNRTH,   12,  12,     4,
C                                         156  UGANDA OFFENSIVE
     *     REAFR,  RCAFR,     8,   8,     4,
C                                         157  CASPIAN DEFENCE
     *     RSSOTH, RGULF,     8,   8,     4 /
