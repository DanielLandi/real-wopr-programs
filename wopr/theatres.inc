! The theatre table: where each strategy of scenarios.inc is fought,
! between whom, and with how much.  The executive plays every one of
! them out (main.f90, play_war) before it prints a row's WINNER, and
! the first rows' flights go to the wall of screens as they are played.
!
! REGION is who can be a side.  PLACE is what a side has, a card a
! place: its region; longitude and latitude in tenths of a degree,
! east and north positive; and what is there:
!    1  a boat on station: it launches, and cannot be aimed at
!    2  a city: a target
!    3  a rocket site, or a city with weapons of its own: both
! Within a region the cards are in the order the other side aims at
! them, and the order its own launchers take their turn.  The two
! powers have the most; nobody else has more than eight.
      integer, parameter :: N_REGION = 35
      integer, parameter :: N_PLACE = 205
      integer, parameter :: R_US = 1, R_SU = 2, R_SIB = 3, R_CHINA = 4, R_JAPAN = 5, R_NATO = 6
      integer, parameter :: R_PACT = 7, R_LEVANT = 8, R_GULF = 9, R_INDIA = 10, R_PAKIS = 11, R_SEUR = 12
      integer, parameter :: R_NAFR = 13, R_SCSEA = 14, R_SEASIA = 15, R_BENGAL = 16, R_CARIB = 17, R_GULFST = 18
      integer, parameter :: R_MEXICO = 19, R_ANDES = 20, R_BRAZIL = 21, R_PLATE = 22, R_CANADA = 23, R_PACIF = 24
      integer, parameter :: R_NATL = 25, R_SNORTH = 26, R_SSOUTH = 27, R_BRIT = 28, R_SCAND = 29, R_BALKAN = 30
      integer, parameter :: R_TURKEY = 31, R_CAFR = 32, R_EAFR = 33, R_SAFR = 34, R_AUSTR = 35
      character(len=16) :: REGION(N_REGION)
      integer :: PLACE(4, N_PLACE)
      integer :: THEATRE(5, N_SCENARIO)
      integer :: th_i, th_k
      data REGION(1:4) / &
         'UNITED STATES', 'SOVIET UNION', 'SOVIET ASIA', 'CHINA' /
      data REGION(5:8) / &
         'JAPAN AND KOREA', 'WESTERN EUROPE', 'EASTERN EUROPE', 'LEVANT' /
      data REGION(9:12) / &
         'PERSIAN GULF', 'INDIA', 'PAKISTAN', 'SOUTHERN EUROPE' /
      data REGION(13:16) / &
         'NORTH AFRICA', 'SOUTH CHINA SEA', 'SOUTHEAST ASIA', 'BAY OF BENGAL' /
      data REGION(17:20) / &
         'CARIBBEAN', 'GULF STATES', 'MEXICO', 'ANDES' /
      data REGION(21:24) / &
         'BRAZIL', 'RIVER PLATE', 'CANADA', 'PACIFIC' /
      data REGION(25:28) / &
         'NORTH ATLANTIC', 'SOVIET NORTH', 'SOVIET SOUTH', 'BRITISH ISLES' /
      data REGION(29:32) / &
         'SCANDINAVIA', 'BALKANS', 'ASIA MINOR', 'CENTRAL AFRICA' /
      data REGION(33:35) / &
         'EAST AFRICA', 'SOUTHERN AFRICA', 'AUSTRALIA' /
! UNITED STATES.  The missile wings of the plains, and the cities.
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 1, 26) / &
         R_US,  -770,  389, 2, &   ! WASHINGTON
         R_US, -1112,  475, 3, &   ! MALMSTROM
         R_US,  -740,  407, 2, &   ! NEW YORK
         R_US, -1014,  484, 3, &   ! MINOT
         R_US,  -876,  419, 2, &   ! CHICAGO
         R_US,  -974,  480, 3, &   ! GRAND FORKS
         R_US, -1182,  341, 2, &   ! LOS ANGELES
         R_US, -1031,  441, 3, &   ! ELLSWORTH
         R_US, -1224,  378, 2, &   ! SAN FRANCISCO
         R_US, -1049,  411, 3, &   ! WARREN
         R_US, -1223,  476, 2, &   ! SEATTLE
         R_US,  -935,  387, 3, &   ! WHITEMAN
         R_US,  -954,  298, 2, &   ! HOUSTON
         R_US,  -973,  376, 3, &   ! MCCONNELL
         R_US,  -830,  423, 2, &   ! DETROIT
         R_US,  -922,  349, 3, &   ! LITTLE ROCK
         R_US,  -711,  424, 2, &   ! BOSTON
         R_US, -1109,  322, 3, &   ! DAVIS-MONTHAN
         R_US, -1050,  397, 2, &   ! DENVER
         R_US, -1036,  415, 3, &   ! WARREN, THE SECOND FIELD
         R_US,  -802,  258, 2, &   ! MIAMI
         R_US,  -968,  328, 2, &   ! DALLAS
         R_US, -1151,  362, 2, &   ! LAS VEGAS
         R_US,  -902,  386, 2, &   ! ST LOUIS
         R_US, -1172,  327, 2, &   ! SAN DIEGO
         R_US,  -763,  369, 2 /    ! NORFOLK
! SOVIET UNION.  The rocket divisions, the boats on station off both American
! coasts, and the cities.
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 27, 56) / &
         R_SU,   376,  558, 2, &   ! MOSCOW
         R_SU,   358,  540, 3, &   ! KOZELSK
         R_SU, -1295,  475, 1, &   ! A BOAT OFF WASHINGTON
         R_SU,   303,  599, 2, &   ! LENINGRAD
         R_SU,   456,  517, 3, &   ! TATISHCHEVO
         R_SU,  -665,  415, 1, &   ! A BOAT OFF CAPE COD
         R_SU,   305,  505, 2, &   ! KIEV
         R_SU,   598,  510, 3, &   ! DOMBAROVSKY
         R_SU,   606,  568, 2, &   ! SVERDLOVSK
         R_SU,   606,  531, 3, &   ! KARTALY
         R_SU, -1280,  402, 1, &   ! A BOAT OFF CALIFORNIA
         R_SU,   829,  550, 2, &   ! NOVOSIBIRSK
         R_SU,   479,  566, 3, &   ! YOSHKAR-OLA
         R_SU,  -705,  356, 1, &   ! A BOAT OFF HATTERAS
         R_SU,  1319,  431, 2, &   ! VLADIVOSTOK
         R_SU,   406,  629, 3, &   ! PLESETSK
         R_SU,   276,  539, 2, &   ! MINSK
         R_SU,   309,  481, 3, &   ! PERVOMAYSK
         R_SU, -1245,  342, 1, &   ! A BOAT OFF LOS ANGELES
         R_SU,   440,  563, 2, &   ! GORKY
         R_SU,   633,  460, 3, &   ! TYURATAM
         R_SU,  -765,  284, 1, &   ! A BOAT OFF FLORIDA
         R_SU,   331,  690, 2, &   ! MURMANSK
         R_SU,   828,  525, 3, &   ! ALEYSK
         R_SU,   499,  404, 2, &   ! BAKU
         R_SU,   898,  553, 3, &   ! UZHUR
         R_SU,   501,  532, 2, &   ! KUYBYSHEV
         R_SU,   692,  413, 2, &   ! TASHKENT
         R_SU,  1043,  523, 2, &   ! IRKUTSK
         R_SU,  1351,  485, 2 /    ! KHABAROVSK
! SOVIET ASIA.  The divisions east of the Urals and the cities they cover.
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 57, 64) / &
         R_SIB,   829,  550, 2, &   ! NOVOSIBIRSK
         R_SIB,   828,  525, 3, &   ! ALEYSK
         R_SIB,  1319,  431, 2, &   ! VLADIVOSTOK
         R_SIB,   898,  553, 3, &   ! UZHUR
         R_SIB,  1043,  523, 2, &   ! IRKUTSK
         R_SIB,  1130,  519, 3, &   ! DROVYANAYA
         R_SIB,  1351,  485, 2, &   ! KHABAROVSK
         R_SIB,  1281,  514, 3 /    ! SVOBODNY
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 65, 70) / &
         R_CHINA,  1164,  399, 3, &   ! PEKING
         R_CHINA,  1215,  312, 3, &   ! SHANGHAI
         R_CHINA,  1234,  418, 3, &   ! SHENYANG
         R_CHINA,  1133,  231, 3, &   ! CANTON
         R_CHINA,  1041,  307, 3, &   ! CHENGTU
         R_CHINA,  1266,  458, 3 /    ! HARBIN
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 71, 76) / &
         R_JAPAN,  1397,  357, 3, &   ! TOKYO
         R_JAPAN,  1270,  376, 3, &   ! SEOUL
         R_JAPAN,  1355,  347, 3, &   ! OSAKA
         R_JAPAN,  1258,  390, 3, &   ! PYONGYANG
         R_JAPAN,  1414,  431, 3, &   ! SAPPORO
         R_JAPAN,  1304,  336, 3 /    ! FUKUOKA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 77, 84) / &
         R_NATO,    -1,  515, 3, &   ! LONDON
         R_NATO,    23,  489, 3, &   ! PARIS
         R_NATO,    44,  508, 3, &   ! BRUSSELS
         R_NATO,    99,  536, 3, &   ! HAMBURG
         R_NATO,    87,  501, 3, &   ! FRANKFURT
         R_NATO,    49,  524, 3, &   ! AMSTERDAM
         R_NATO,   116,  481, 3, &   ! MUNICH
         R_NATO,    92,  455, 3 /    ! MILAN
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 85, 92) / &
         R_PACT,   134,  525, 3, &   ! BERLIN
         R_PACT,   210,  522, 3, &   ! WARSAW
         R_PACT,   144,  501, 3, &   ! PRAGUE
         R_PACT,   190,  475, 3, &   ! BUDAPEST
         R_PACT,   276,  539, 3, &   ! MINSK
         R_PACT,   305,  505, 3, &   ! KIEV
         R_PACT,   199,  501, 3, &   ! CRACOW
         R_PACT,   186,  544, 3 /    ! DANZIG
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 93, 96) / &
         R_LEVANT,   352,  318, 3, &   ! JERUSALEM
         R_LEVANT,   363,  335, 3, &   ! DAMASCUS
         R_LEVANT,   312,  300, 3, &   ! CAIRO
         R_LEVANT,   392,  215, 3 /    ! JIDDA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 97, 100) / &
         R_GULF,   444,  333, 3, &   ! BAGHDAD
         R_GULF,   514,  357, 3, &   ! TEHRAN
         R_GULF,   467,  247, 3, &   ! RIYADH
         R_GULF,   553,  253, 3 /    ! DUBAI
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 101, 104) / &
         R_INDIA,   772,  286, 3, &   ! DELHI
         R_INDIA,   729,  191, 3, &   ! BOMBAY
         R_INDIA,   884,  226, 3, &   ! CALCUTTA
         R_INDIA,   803,  131, 3 /    ! MADRAS
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 105, 106) / &
         R_PAKIS,   670,  249, 3, &   ! KARACHI
         R_PAKIS,   743,  315, 3 /    ! LAHORE
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 107, 113) / &
         R_SEUR,   125,  419, 3, &   ! ROME
         R_SEUR,   -37,  404, 3, &   ! MADRID
         R_SEUR,   237,  380, 3, &   ! ATHENS
         R_SEUR,    22,  414, 3, &   ! BARCELONA
         R_SEUR,   143,  408, 3, &   ! NAPLES
         R_SEUR,    54,  433, 3, &   ! MARSEILLE
         R_SEUR,   -91,  387, 3 /    ! LISBON
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 114, 117) / &
         R_NAFR,    31,  367, 3, &   ! ALGIERS
         R_NAFR,   132,  329, 3, &   ! TRIPOLI
         R_NAFR,   102,  368, 3, &   ! TUNIS
         R_NAFR,   -76,  336, 3 /    ! CASABLANCA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 118, 121) / &
         R_SCSEA,  1142,  223, 3, &   ! HONG KONG
         R_SCSEA,  1215,  250, 3, &   ! TAIPEI
         R_SCSEA,  1058,  210, 3, &   ! HANOI
         R_SCSEA,  1210,  146, 3 /    ! MANILA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 122, 125) / &
         R_SEASIA,  1005,  138, 3, &   ! BANGKOK
         R_SEASIA,  1067,  108, 3, &   ! SAIGON
         R_SEASIA,  1038,   13, 3, &   ! SINGAPORE
         R_SEASIA,  1068,  -62, 3 /    ! JAKARTA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 126, 127) / &
         R_BENGAL,   904,  237, 3, &   ! DACCA
         R_BENGAL,   962,  168, 3 /    ! RANGOON
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 128, 131) / &
         R_CARIB,  -824,  231, 3, &   ! HAVANA
         R_CARIB,  -795,   90, 3, &   ! PANAMA
         R_CARIB,  -669,  105, 3, &   ! CARACAS
         R_CARIB,  -905,  146, 3 /    ! GUATEMALA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 132, 136) / &
         R_GULFST,  -802,  258, 3, &   ! MIAMI
         R_GULFST,  -954,  298, 3, &   ! HOUSTON
         R_GULFST,  -901,  300, 3, &   ! NEW ORLEANS
         R_GULFST,  -968,  328, 3, &   ! DALLAS
         R_GULFST,  -844,  337, 3 /    ! ATLANTA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 137, 139) / &
         R_MEXICO,  -991,  194, 3, &   ! MEXICO CITY
         R_MEXICO, -1033,  207, 3, &   ! GUADALAJARA
         R_MEXICO, -1003,  257, 3 /    ! MONTERREY
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 140, 143) / &
         R_ANDES,  -741,   47, 3, &   ! BOGOTA
         R_ANDES,  -770, -120, 3, &   ! LIMA
         R_ANDES,  -785,   -2, 3, &   ! QUITO
         R_ANDES,  -681, -165, 3 /    ! LA PAZ
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 144, 148) / &
         R_BRAZIL,  -466, -235, 3, &   ! SAO PAULO
         R_BRAZIL,  -432, -229, 3, &   ! RIO DE JANEIRO
         R_BRAZIL,  -479, -158, 3, &   ! BRASILIA
         R_BRAZIL,  -349,  -81, 3, &   ! RECIFE
         R_BRAZIL,  -385, -129, 3 /    ! BAHIA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 149, 151) / &
         R_PLATE,  -584, -346, 3, &   ! BUENOS AIRES
         R_PLATE,  -707, -335, 3, &   ! SANTIAGO
         R_PLATE,  -562, -349, 3 /    ! MONTEVIDEO
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 152, 157) / &
         R_CANADA,  -757,  454, 3, &   ! OTTAWA
         R_CANADA,  -794,  437, 3, &   ! TORONTO
         R_CANADA,  -736,  455, 3, &   ! MONTREAL
         R_CANADA, -1231,  493, 3, &   ! VANCOUVER
         R_CANADA,  -971,  499, 3, &   ! WINNIPEG
         R_CANADA, -1135,  535, 3 /    ! EDMONTON
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 158, 161) / &
         R_PACIF, -1579,  213, 3, &   ! HONOLULU
         R_PACIF,  1448,  135, 3, &   ! GUAM
         R_PACIF, -1499,  612, 3, &   ! ANCHORAGE
         R_PACIF, -1477,  648, 3 /    ! FAIRBANKS
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 162, 165) / &
         R_NATL,  -219,  641, 3, &   ! REYKJAVIK
         R_NATL,  -636,  446, 3, &   ! HALIFAX
         R_NATL,  -763,  369, 3, &   ! NORFOLK
         R_NATL,    53,  604, 3 /    ! BERGEN
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 166, 169) / &
         R_SNORTH,   331,  690, 3, &   ! MURMANSK
         R_SNORTH,   405,  645, 3, &   ! ARKHANGELSK
         R_SNORTH,   303,  599, 3, &   ! LENINGRAD
         R_SNORTH,   406,  629, 3 /    ! PLESETSK
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 170, 173) / &
         R_SSOUTH,   335,  446, 3, &   ! SEVASTOPOL
         R_SSOUTH,   397,  472, 3, &   ! ROSTOV
         R_SSOUTH,   448,  417, 3, &   ! TBILISI
         R_SSOUTH,   499,  404, 3 /    ! BAKU
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 174, 178) / &
         R_BRIT,   -19,  525, 3, &   ! BIRMINGHAM
         R_BRIT,   -22,  535, 3, &   ! MANCHESTER
         R_BRIT,   -42,  559, 3, &   ! GLASGOW
         R_BRIT,   -32,  559, 3, &   ! EDINBURGH
         R_BRIT,   -63,  533, 3 /    ! DUBLIN
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 179, 182) / &
         R_SCAND,   107,  599, 3, &   ! OSLO
         R_SCAND,   181,  593, 3, &   ! STOCKHOLM
         R_SCAND,   126,  557, 3, &   ! COPENHAGEN
         R_SCAND,   249,  602, 3 /    ! HELSINKI
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 183, 187) / &
         R_BALKAN,   205,  448, 3, &   ! BELGRADE
         R_BALKAN,   233,  427, 3, &   ! SOFIA
         R_BALKAN,   261,  444, 3, &   ! BUCHAREST
         R_BALKAN,   159,  458, 3, &   ! ZAGREB
         R_BALKAN,   184,  439, 3 /    ! SARAJEVO
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 188, 189) / &
         R_TURKEY,   289,  410, 3, &   ! ISTANBUL
         R_TURKEY,   329,  399, 3 /    ! ANKARA
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 190, 193) / &
         R_CAFR,   153,  -43, 3, &   ! KINSHASA
         R_CAFR,    34,   65, 3, &   ! LAGOS
         R_CAFR,   132,  -88, 3, &   ! LUANDA
         R_CAFR,  -174,  147, 3 /    ! DAKAR
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 194, 196) / &
         R_EAFR,   325,  156, 3, &   ! KHARTOUM
         R_EAFR,   387,   90, 3, &   ! ADDIS ABABA
         R_EAFR,   368,  -13, 3 /    ! NAIROBI
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 197, 200) / &
         R_SAFR,   280, -262, 3, &   ! JOHANNESBURG
         R_SAFR,   184, -339, 3, &   ! CAPE TOWN
         R_SAFR,   326, -259, 3, &   ! MAPUTO
         R_SAFR,   475, -189, 3 /    ! TANANARIVE
      data ((PLACE(th_k, th_i), th_k = 1, 4), th_i = 201, 205) / &
         R_AUSTR,  1512, -339, 3, &   ! SYDNEY
         R_AUSTR,  1449, -378, 3, &   ! MELBOURNE
         R_AUSTR,  1159, -319, 3, &   ! PERTH
         R_AUSTR,  1530, -275, 3, &   ! BRISBANE
         R_AUSTR,  1748, -369, 3 /    ! AUCKLAND
!
! THEATRE is the strategies, a card a strategy, in the order of
! scenarios.inc: the side that moves first; the side that answers; the
! warheads each of them has; and how many go in one salvo.  Where a
! name says who fights whom the card says the same.  Where it names one
! country, or a sea, the other side is a neighbour across a border or
! the water.  Where it names nobody (INADVERTENT INCIDENT), or
! one of the powers alone, the two powers are the sides.  The last word
! of a name is how the war is fought: HEAVY, MAXIMUM, MASSIVE and
! THEATERWIDE have twelve warheads a side, and MINIMAL, LIGHT, LIMITED
! and LOCAL six, where the rest have eight; SURPRISE, PREEMPTIVE,
! SUDDEN, DECAPITATING, STRIKE, SURGICAL and THRUST send everything in
! the first salvo, where the rest send four at a time.  The powers
! themselves have eighteen and send six -- or, in a FIRST STRIKE,
! twenty-four at once against the fourteen the other keeps on alert.
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 1, 4) / &
         R_SU,      R_US,      24, 14, 24, &   ! USSR FIRST STRIKE
         R_US,      R_SU,      24, 14, 24, &   ! U.S. FIRST STRIKE
         R_NATO,    R_PACT,     8,  8,  4, &   ! NATO / WARSAW PACT
         R_CHINA,   R_JAPAN,    8,  8,  4 /    ! FAR EAST STRATEGY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 5, 8) / &
         R_US,      R_SU,      18, 18,  6, &   ! US USSR ESCALATION
         R_LEVANT,  R_GULF,     8,  8,  4, &   ! MIDDLE EAST WAR
         R_SIB,     R_CHINA,    8,  8,  4, &   ! USSR CHINA ATTACK
         R_INDIA,   R_PAKIS,    8,  8,  4 /    ! INDIA PAKISTAN WAR
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 9, 12) / &
         R_SEUR,    R_NAFR,     8,  8,  4, &   ! MEDITERRANEAN WAR
         R_SCSEA,   R_CHINA,    8,  8,  4, &   ! HONGKONG VARIANT
         R_SEASIA,  R_CHINA,    8,  8,  8, &   ! SEATO DECAPITATING
         R_CARIB,   R_GULFST,   8,  8,  4 /    ! CUBAN PROVOCATION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 13, 16) / &
         R_US,      R_SU,      18, 18,  6, &   ! INADVERTENT INCIDENT
         R_US,      R_SU,      18, 18,  6, &   ! U.S. DOMESTIC
         R_NATL,    R_SNORTH,  12, 12,  4, &   ! ATLANTIC HEAVY
         R_CARIB,   R_GULFST,   8,  8,  4 /    ! CUBAN PARAMILITARY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 17, 20) / &
         R_CARIB,   R_MEXICO,   8,  8,  8, &   ! NICARAGUAN PREEMPTIVE
         R_PACIF,   R_SIB,      8,  8,  4, &   ! PACIFIC TERRITORIAL
         R_BENGAL,  R_SEASIA,  12, 12,  4, &   ! BURMESE THEATERWIOE
         R_TURKEY,  R_SSOUTH,   8,  8,  4 /    ! TURKISH DECOY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 21, 24) / &
         R_NATO,    R_PACT,     8,  8,  4, &   ! NATO ALERT
         R_PLATE,   R_BRAZIL,   8,  8,  4, &   ! ARGENTINA ESCALATION
         R_NATL,    R_SNORTH,  12, 12,  4, &   ! ICELAND MAXIMUM
         R_GULF,    R_LEVANT,  12, 12,  4 /    ! ARABIAN THEATERWIDE
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 25, 28) / &
         R_US,      R_SU,      18, 18,  6, &   ! U.S. SUBVERSION
         R_AUSTR,   R_SEASIA,   8,  8,  4, &   ! AUSTRAILIAN MANEUVER
         R_GULF,    R_LEVANT,   8,  8,  4, &   ! ARABIAN DIVERSION
         R_NATO,    R_PACT,     6,  6,  4 /    ! NATO LIMITED
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 29, 32) / &
         R_EAFR,    R_NAFR,     8,  8,  8, &   ! SUDAN SURPRISE
         R_NATO,    R_PACT,     8,  8,  4, &   ! NATO TERRITORIAL
         R_CAFR,    R_SAFR,     8,  8,  4, &   ! ZAIRE ALLIANCE
         R_NATL,    R_SNORTH,   8,  8,  4 /    ! ICELANDIC INCIDENT
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 33, 36) / &
         R_BRIT,    R_PACT,     8,  8,  4, &   ! ENGLISH ESCALATION
         R_CAFR,    R_SAFR,     8,  8,  4, &   ! ZAIRE CAMPAIGN
         R_PACT,    R_NATO,     8,  8,  4, &   ! EASTERN PARAMILITARY
         R_LEVANT,  R_GULF,    12, 12,  4 /    ! MIDDLE EAST HEAVY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 37, 40) / &
         R_MEXICO,  R_GULFST,   8,  8,  4, &   ! MEXICAN TAKEOVER
         R_CAFR,    R_NAFR,     8,  8,  4, &   ! CHAD ALERT
         R_GULF,    R_LEVANT,   8,  8,  4, &   ! SAUDI MANEUVER
         R_CAFR,    R_SAFR,     8,  8,  4 /    ! AFRICAN TERRITORIAL
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 41, 44) / &
         R_EAFR,    R_LEVANT,   8,  8,  4, &   ! ETHIOPIAN ESCALATION
         R_CANADA,  R_SNORTH,   8,  8,  4, &   ! CANADIAN INCIDENT
         R_TURKEY,  R_SSOUTH,  12, 12,  4, &   ! TURKISH HEAVY
         R_NATO,    R_PACT,     8,  8,  4 /    ! NATO INCURSION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 45, 48) / &
         R_SU,      R_US,      18, 18,  6, &   ! U.S. DEFENCE
         R_SEASIA,  R_SCSEA,   12, 12,  4, &   ! CAMBODIAN HEAVY
         R_PACT,    R_NATO,     8,  8,  4, &   ! PACT MEDIAN
         R_SNORTH,  R_NATL,     6,  6,  4 /    ! ARCTIC MINIMAL
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 49, 52) / &
         R_MEXICO,  R_GULFST,   8,  8,  4, &   ! MEXICAN DOMESTIC
         R_SCSEA,   R_CHINA,   12, 12,  4, &   ! TAIWAN THEATERWIDE
         R_PACIF,   R_SIB,      8,  8,  4, &   ! PACIFIC MANEUVER
         R_SEUR,    R_NAFR,     8,  8,  4 /    ! PORTUGAL REVOLUTION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 53, 56) / &
         R_BALKAN,  R_SEUR,     8,  8,  4, &   ! ALBANIAN DECOY
         R_LEVANT,  R_GULF,     6,  6,  4, &   ! PALISTANIAN LOCAL
         R_NAFR,    R_SEUR,     6,  6,  4, &   ! MOROCCAN MINIMAL
         R_BALKAN,  R_TURKEY,   8,  8,  4 /    ! BULGARIAN DIVERSION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 57, 60) / &
         R_PACT,    R_NATO,     8,  8,  4, &   ! CZECH OPTION
         R_NATO,    R_PACT,     8,  8,  4, &   ! FRENCH ALLIANCE
         R_GULF,    R_LEVANT,   8,  8,  4, &   ! ARABIAN CLANDESTINE
         R_CAFR,    R_EAFR,     8,  8,  4 /    ! GABON REBELLION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 61, 64) / &
         R_SCAND,   R_SNORTH,  12, 12,  4, &   ! NORTHERN MAXIMUM
         R_NAFR,    R_SEUR,     8,  8,  8, &   ! ALGERIAN SURPRISE
         R_BRIT,    R_PACT,     8,  8,  4, &   ! WELSH PARAMILITARY
         R_SEASIA,  R_CHINA,    8,  8,  4 /    ! SEATO TAKEOVER
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 65, 68) / &
         R_PACIF,   R_JAPAN,    8,  8,  4, &   ! HAWAIIAN ESCALATION
         R_GULF,    R_SSOUTH,   8,  8,  4, &   ! IRANIAN MANEUVER
         R_NATO,    R_PACT,     8,  8,  4, &   ! NATO CONTAINMENT
         R_NATO,    R_PACT,     8,  8,  4 /    ! SWISS INCIDENT
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 69, 72) / &
         R_CARIB,   R_GULFST,   6,  6,  4, &   ! CUBAN MINIMAL
         R_CAFR,    R_NAFR,     8,  8,  4, &   ! CHAD ALERT
         R_NATL,    R_SNORTH,   8,  8,  4, &   ! ICELAND ESCALATION
         R_SCSEA,   R_SEASIA,   8,  8,  4 /    ! VIETNAMESE RETALIATION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 73, 76) / &
         R_LEVANT,  R_GULF,     8,  8,  4, &   ! SYRIAN PROVOCATION
         R_NAFR,    R_SEUR,     6,  6,  4, &   ! LIBYAN LOCAL
         R_CAFR,    R_EAFR,     8,  8,  4, &   ! GABON TAKEOVER
         R_BALKAN,  R_SSOUTH,   8,  8,  4 /    ! ROMAINIAN WAR
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 77, 80) / &
         R_LEVANT,  R_GULF,     8,  8,  4, &   ! MIDDLE EAST OFFENSIVE
         R_SCAND,   R_PACT,    12, 12,  4, &   ! DENMARK MASSIVE
         R_PLATE,   R_ANDES,    8,  8,  4, &   ! CHILE CONFRONTATION
         R_SAFR,    R_CAFR,     8,  8,  4 /    ! S.AFRICAN SUBVERSION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 81, 84) / &
         R_SU,      R_US,      18, 18,  6, &   ! USSR ALERT
         R_CARIB,   R_MEXICO,   8,  8,  8, &   ! NICARAGUAN THRUST
         R_NATL,    R_SNORTH,   8,  8,  4, &   ! GREENLAND DOMESTIC
         R_NATL,    R_SNORTH,  12, 12,  4 /    ! ICELAND HEAVY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 85, 88) / &
         R_EAFR,    R_CAFR,     8,  8,  4, &   ! KENYA OPTION
         R_PACIF,   R_SIB,      8,  8,  4, &   ! PACIFIC DEFENSE
         R_EAFR,    R_CAFR,    12, 12,  4, &   ! UGANDA MAXIMUM
         R_SEASIA,  R_BENGAL,   8,  8,  4 /    ! THAI SUBVERSION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 89, 92) / &
         R_BALKAN,  R_SSOUTH,   8,  8,  8, &   ! ROMAINIAN STRIKE
         R_PAKIS,   R_INDIA,    8,  8,  4, &   ! PAKISTAN SOVEREIGNTY
         R_SIB,     R_PAKIS,    8,  8,  4, &   ! AFGHAN MISDIRECTION
         R_SEASIA,  R_BENGAL,   8,  8,  4 /    ! THAI VARIATION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 93, 96) / &
         R_SCAND,   R_SNORTH,   8,  8,  4, &   ! NORTHERN TERRITORIAL
         R_PACT,    R_NATO,     8,  8,  4, &   ! POLISH PARAMILITARY
         R_SAFR,    R_CAFR,     8,  8,  4, &   ! S.AFRICAN OFFENSIVE
         R_CARIB,   R_ANDES,    8,  8,  4 /    ! PANAMA MISDIRECTION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 97, 100) / &
         R_SCAND,   R_SNORTH,   8,  8,  4, &   ! SCANDINAVIAN DOMESTIC
         R_LEVANT,  R_GULF,     8,  8,  8, &   ! JORDAN PREEMPTIVE
         R_BRIT,    R_PACT,     8,  8,  8, &   ! ENGLISH THRUST
         R_BENGAL,  R_SEASIA,   8,  8,  4 /    ! BRUMESE MANEUVER
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 101, 104) / &
         R_SEUR,    R_NAFR,     8,  8,  4, &   ! SPAIN COUNTER
         R_GULF,    R_LEVANT,   8,  8,  4, &   ! ARABIAN OFFENSIVE
         R_CAFR,    R_NAFR,     8,  8,  4, &   ! CHAD INTERDICTION
         R_SCSEA,   R_CHINA,    8,  8,  4 /    ! TAIWAN MISDIRECTION
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 105, 108) / &
         R_BENGAL,  R_INDIA,   12, 12,  4, &   ! BANGLADESH THEATERWIDE
         R_EAFR,    R_LEVANT,   6,  6,  4, &   ! ETHIOPIAN LOCAL
         R_SEUR,    R_BALKAN,   8,  8,  4, &   ! ITALIAN TAKEOVER
         R_SCSEA,   R_SEASIA,   8,  8,  4 /    ! VIETNAMESE INCIDENT
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 109, 112) / &
         R_BRIT,    R_PACT,     8,  8,  8, &   ! ENGLISH PREEMPTIVE
         R_SCAND,   R_PACT,     8,  8,  4, &   ! DENMARK ALTERNATE
         R_SEASIA,  R_BENGAL,   8,  8,  4, &   ! THAI CONFRONTATION
         R_SCSEA,   R_CHINA,    8,  8,  8 /    ! TAIWAN SURPRISE
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 113, 116) / &
         R_BRAZIL,  R_PLATE,    8,  8,  8, &   ! BRAZILIAN STRIKE
         R_ANDES,   R_CARIB,    8,  8,  8, &   ! VENEZUELA SUDDEN
         R_SEASIA,  R_SCSEA,    8,  8,  4, &   ! MAYLASIAN ALERT
         R_LEVANT,  R_NAFR,     8,  8,  4 /    ! ISREAL DISCRETIONARY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 117, 120) / &
         R_NAFR,    R_SEUR,     8,  8,  4, &   ! LIBYAN ACTION
         R_LEVANT,  R_GULF,     8,  8,  4, &   ! PALISTANIAN TACTIAL
         R_NATO,    R_PACT,     8,  8,  4, &   ! NATO ALTERNATE
         R_TURKEY,  R_LEVANT,   8,  8,  4 /    ! CYPRESS MANEUVER
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 121, 124) / &
         R_LEVANT,  R_NAFR,     8,  8,  4, &   ! EGYPT MISDIRECTION
         R_BENGAL,  R_INDIA,    8,  8,  8, &   ! BANGLADESH THRUST
         R_EAFR,    R_CAFR,     8,  8,  4, &   ! KENYA DEFENCE
         R_BENGAL,  R_INDIA,    8,  8,  4 /    ! BANGLADESH CONTAINMENT
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 125, 128) / &
         R_SCSEA,   R_SEASIA,   8,  8,  8, &   ! VIETNAMESE STRIKE
         R_BALKAN,  R_SEUR,     8,  8,  4, &   ! ALBANIAN CONTAINMENT
         R_CAFR,    R_EAFR,     8,  8,  8, &   ! GABON SURPRISE
         R_GULF,    R_LEVANT,   8,  8,  4 /    ! IRAQ SOVEREIGNTY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 129, 132) / &
         R_SCSEA,   R_SEASIA,   8,  8,  8, &   ! VIETNAMESE SUDDEN
         R_LEVANT,  R_TURKEY,   8,  8,  4, &   ! LEBANON INTERDICTION
         R_SCSEA,   R_CHINA,    8,  8,  4, &   ! TAIWAN DOMESTIC
         R_NAFR,    R_SEUR,     8,  8,  4 /    ! ALGERIAN SOVEREIGNTY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 133, 136) / &
         R_GULF,    R_LEVANT,   8,  8,  8, &   ! ARABIAN STRIKE
         R_NATL,    R_SNORTH,   8,  8,  8, &   ! ATLANTIC SUDDEN
         R_CHINA,   R_SIB,      8,  8,  8, &   ! MONGOLIAN THRUST
         R_PACT,    R_NATO,     8,  8,  4 /    ! POLISH DECOY
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 137, 140) / &
         R_SIB,     R_PACIF,    8,  8,  4, &   ! ALASKAN DISCRETIONARY
         R_CANADA,  R_SNORTH,   8,  8,  8, &   ! CANADIAN THRUST
         R_GULF,    R_LEVANT,   6,  6,  4, &   ! ARABIAN LIGHT
         R_SAFR,    R_CAFR,     8,  8,  4 /    ! S.AFRICAN DOMESTIC
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 141, 144) / &
         R_NAFR,    R_SEUR,     8,  8,  4, &   ! TUNISIAN INCIDENT
         R_SEASIA,  R_SCSEA,    8,  8,  4, &   ! MAYLASIAN MANEUVER
         R_CARIB,   R_GULFST,   8,  8,  4, &   ! JAMAICA DECOY
         R_SEASIA,  R_SCSEA,    6,  6,  4 /    ! MAYLASIAN MINIMAL
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 145, 148) / &
         R_SU,      R_US,      18, 18,  6, &   ! RUSSIAN SOVEREIGNTY
         R_CAFR,    R_NAFR,     8,  8,  4, &   ! CHAD OPTION
         R_BENGAL,  R_INDIA,    8,  8,  4, &   ! BANGLADESH WAR
         R_BENGAL,  R_SEASIA,   8,  8,  4 /    ! BURMESE CONTAINMENT
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 149, 152) / &
         R_CHINA,   R_JAPAN,   12, 12,  4, &   ! ASIAN THEATERWIDE
         R_BALKAN,  R_TURKEY,   8,  8,  4, &   ! BULGARIAN CLANDESTINE
         R_NATL,    R_SNORTH,   8,  8,  4, &   ! GREENLAND INCURSION
         R_LEVANT,  R_NAFR,     8,  8,  8 /    ! EGYPT SURGICAL
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 153, 156) / &
         R_PACT,    R_NATO,    12, 12,  4, &   ! CZECH HEAVY
         R_SCSEA,   R_CHINA,    8,  8,  4, &   ! TAIWAN CONFRONTATION
         R_NATL,    R_SNORTH,  12, 12,  4, &   ! GREENLAND MAXIMUM
         R_EAFR,    R_CAFR,     8,  8,  4 /    ! UGANDA OFFENSIVE
      data ((THEATRE(th_k, th_i), th_k = 1, 5), th_i = 157, 157) / &
         R_SSOUTH,  R_GULF,     8,  8,  4 /    ! CASPIAN DEFENCE
