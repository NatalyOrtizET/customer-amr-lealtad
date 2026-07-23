/* ==========================================================================
   DEPURACIÓN DE SOCIOS - Query Unificado para Amazon Redshift
   Conversión de scripts SAS (00-15) a SQL Redshift
   
   Descripción: Identifica socios Classic elegibles para depuración,
                excluyendo socios de alto valor, y genera banderas de
                comportamiento para segmentación.
   
   Parámetros:
     - FECHA_CORTE: Fecha desde la cual se consideran transacciones (default '2012-01-01')
     - PROGRAM: Programa a evaluar ('PMS' para individual)
   ========================================================================== */

-- ============================================================================
-- PASO 00: VISTAS BASE - Filtros de transacciones
-- ============================================================================
DROP TABLE IF EXISTS #air_act;
CREATE TEMP TABLE #air_act AS
SELECT *
FROM ldz_cust_eng.ldz_air_activities_view_dyn
WHERE transaction_date >= '2012-01-01'::DATE
  AND activity_date >= '2012-01-01'::DATE
  AND program_ind = 'PMS';

DROP TABLE IF EXISTS #nair_act;
CREATE TEMP TABLE #nair_act AS
SELECT *
FROM ldz_cust_eng.ldz_nair_activities_view_dyn
WHERE transaction_date >= '2012-01-01'::DATE
  AND activity_date >= '2012-01-01'::DATE
  AND program_ind = 'PMS';

DROP TABLE IF EXISTS #rewards_txs;
CREATE TEMP TABLE #rewards_txs AS
SELECT *
FROM ldz_cust_eng.ldz_rewards_transactions_view
WHERE transaction_date >= '2012-01-01'::DATE
  AND program_ind = 'PMS';

-- ============================================================================
-- PASO 01: MTP - Socios con suscripción MTP vigente (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #mtp;
CREATE TEMP TABLE #mtp AS
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_status_enhancements
WHERE cobrand_status = 'V'
  AND enhancement_code IN ('MKMPA','MKMPB','MKMPC','MKMPD','MKMPE',
                           'MKMPF','MKMPG','MKMPH','MKMBIS');

-- ============================================================================
-- PASO 02: COBRAND - Socios con cobrand AMX, SE o IND vigente (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #cobrand;
CREATE TEMP TABLE #cobrand AS
SELECT DISTINCT membership_number,
       CASE
           WHEN enhancement_code IN ('AMXPLT','AMXGRN','AMXGLD') THEN 'AMX'
           WHEN enhancement_code IN ('SEIFNT','SEPLAT','SECLAS') THEN 'SE'
           WHEN enhancement_code IN ('SFIASC','SFIASA','SFIELE','SFIELA','SFIHRZ','SFIHRA','SFIDBT') THEN 'IND'
           ELSE ''
       END AS con_cobran
FROM ldz_cust_eng.ldz_status_enhancements
WHERE cobrand_status = 'V'
  AND enhancement_code IN ('SEIFNT','SEPLAT','SECLAS',
                           'AMXPLT','AMXGRN','AMXGLD',
                           'SFIASC','SFIASA','SFIELE','SFIELA','SFIHRZ','SFIHRA','SFIDBT');

-- ============================================================================
-- PASO 03: REPRESENTANTES LEGALES - Socios corporativos activos (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #legal;
CREATE TEMP TABLE #legal AS
SELECT DISTINCT mem_number_individual AS membership_number,
       person_id_individual,
       org_id
FROM ldz_cust_eng.ldz_golden_record_corp
WHERE mem_number_individual IS NOT NULL
  AND mem_number_individual <> ''
  AND estatus_cris = 'ACT'
  AND ind_test7 = 0
  AND ind_test = 0;

-- ============================================================================
-- PASO 04: FAMILY POOL - Socios en pool familiar (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #family_pool;
CREATE TEMP TABLE #family_pool AS
SELECT DISTINCT active_card_no
FROM ldz_cust_eng.ldz_programme_memberships
WHERE fam_family_id IS NOT NULL;

-- ============================================================================
-- PASO 05: DESAFÍOS - Socios con desafío vigente (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #desaf;
CREATE TEMP TABLE #desaf AS
SELECT DISTINCT membership_number
FROM ldz_cust_eng.ldz_status_enhancements
WHERE enhancement_code = 'DESAF'
  AND cobrand_status = 'V';

-- ============================================================================
-- PASO 06: SOCIOS 24 MESES - Inscritos en últimos 24 meses (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #socios_24m;
CREATE TEMP TABLE #socios_24m AS
SELECT membership_number,
       join_date
FROM ldz_cust_eng.ldz_golden_record
WHERE join_date >= DATE_TRUNC('month', DATEADD(MONTH, -24, CURRENT_DATE))
ORDER BY join_date;

-- ============================================================================
-- PASO 07: CUENTAS TEST PRODUCTIVAS (excluir)
-- ============================================================================
DROP TABLE IF EXISTS #cts_test_prod;
CREATE TEMP TABLE #cts_test_prod (membership_number VARCHAR(11));

INSERT INTO #cts_test_prod (membership_number) VALUES
('994000016'),('990000010'),('990000028'),('990000051'),('990000044'),
('990000036'),('970011540'),('994000289'),('970011516'),('970011557'),
('970011581'),('970011573'),('970011565'),('993000249'),('989999974'),
('989999933'),('989999941'),('989999958'),('989999982'),('989999990'),
('990000176'),('994000198'),('994000156'),('994000164'),('994000214'),
('994000222'),('994000230'),('994000248'),('994000263'),('990000069'),
('990000077'),('990000085'),('990000093'),('990000168'),('990000127'),
('990000135'),('990000143'),('990000150'),('990000119'),('994000115'),
('994000123'),('815774641'),('994000271'),('994000149'),('242902179'),
('242902187'),('242902195'),('242902203'),('242901213'),('242901221'),
('242901239'),('242901247'),('242901254'),('242901262'),('242901270'),
('242901288'),('242901296'),('242901304'),('242901312'),('242901320'),
('242901338'),('242901346'),('242901353'),('242901361'),('242901379'),
('242901387'),('242901395'),('242901403'),('242901411'),('242901429'),
('242901437'),('242901445'),('242901452'),('242901460'),('242901478'),
('242901486'),('242901494'),('242901502'),('242901510'),('242901528'),
('242901536'),('242901544'),('242901551'),('242901569'),('242901577'),
('242901585'),('242901593'),('242901601'),('242901619'),('242901627'),
('242901635'),('242901643'),('242901650'),('242901668'),('242901676'),
('242901684'),('242901692'),('242901700'),('242901718'),('242901726'),
('242901734'),('242901742'),('242901759'),('242901767'),('242901775'),
('242901783'),('242901791'),('242901809'),('242901817'),('242901825'),
('242901833'),('242901841'),('242901858'),('242901866'),('242901874'),
('242901882'),('242901890'),('242901908'),('242901916'),('242901924'),
('242901932'),('242901940'),('242901957'),('242901965'),('242901973'),
('242901981'),('242901999'),('242902005'),('242902013'),('242902021'),
('242902039'),('242902047'),('242902054'),('242902062'),('242902070'),
('242902088'),('242902096'),('242902104'),('242902112'),('242902120'),
('242902138'),('242902146'),('242902153'),('242902161'),('815774617'),
('681789863'),('814213971'),('814656476'),('814656468'),('681728499'),
('811008218'),('994000024'),('243994068'),('243994076'),('243994084'),
('243994092'),('243994100'),('243994118'),('243994126'),('243994134'),
('243994142'),('243994159'),('243994167'),('243994175'),('243994183'),
('243994191'),('243994209'),('243994217'),('243988623'),('243988631'),
('243988649'),('243988656'),('243988664'),('243988672'),('243988680'),
('243988698'),('243988706'),('243988714'),('243988722'),('243988730'),
('243988748'),('243988755'),('243988763'),('243988771'),('243988789'),
('243988797'),('243988805'),('243988813'),('243988821'),('243991585'),
('243991593'),('243991601'),('243991619'),('243991627'),('243991635'),
('243991643'),('243991650'),('243991668'),('243991676'),('243991684'),
('243991692'),('243991700'),('243991718'),('243991726'),('243991734'),
('243991742'),('243991759'),('243991767'),('243997020'),('243997038'),
('243997046'),('243997053'),('243997061'),('243997079'),('243997087'),
('243997095'),('243997103'),('243997111'),('243997129'),('243997137'),
('243997145'),('243997152'),('243997160'),('243997178'),('243997186'),
('243997194'),('243988839'),('243988847'),('243988854'),('243988862'),
('243988870'),('243988888'),('243988896'),('243988904'),('243988912'),
('243988920'),('243988938'),('243988946'),('243988953'),('243988961'),
('243994225'),('243994233'),('243994241'),('243994258'),('243994266'),
('243994274'),('243994282'),('243994290'),('243994308'),('243994316'),
('243994324'),('243994332'),('243994340'),('243994357'),('243994365'),
('243994373'),('243994381'),('243994399'),('243994407'),('243994415'),
('243994423'),('243994431'),('243994449'),('243997202'),('243997210'),
('243991775'),('243991783'),('243991791'),('243991809'),('243991817'),
('243991825'),('243991833'),('243991841'),('243991858'),('243991866'),
('243991874'),('243991882'),('243991890'),('243991908'),('243991916'),
('243991924'),('243991932'),('243991940'),('243991957'),('243991965'),
('243991973'),('243991981'),('243991999'),('243992005'),('243992013'),
('243992021'),('243992039'),('243992047'),('243992054'),('243992062'),
('243992070'),('243992088'),('243992096'),('243992104'),('243992112'),
('243994456'),('243994464'),('243994472'),('243994480'),('243994498'),
('243994506'),('243994514'),('243994522'),('243994530'),('243994548'),
('243994555'),('243994563'),('243988979'),('243988987'),('243988995'),
('243989001'),('243989019'),('243989027'),('243989035'),('243989043'),
('243989050'),('243989068'),('243989076'),('243989084'),('243989092'),
('243989100'),('243989118'),('243989126'),('243989134'),('243989142'),
('243989159'),('243989167'),('243989175'),('243989183'),('243989191'),
('243989209'),('243989217'),('243992120'),('243992138'),('243992146'),
('243992153'),('243992161'),('243992179'),('243992187'),('243992195'),
('243992203'),('243992211'),('243992229'),('243992237'),('243992245'),
('243992252'),('243992260'),('243992278'),('243992286'),('243992294'),
('243992302'),('243992310'),('243992328'),('243992336'),('243992344'),
('243992351'),('243992369'),('243992377'),('243992385'),('243992393'),
('243992401'),('243992419'),('243992427'),('243992435'),('243992443'),
('243989225'),('243989233'),('243989241'),('243989258'),('243989266'),
('243989274'),('243989282'),('243989290'),('243989308'),('243989316'),
('243994571'),('243994589'),('243994597'),('243994605'),('243994613'),
('243994621'),('243994639'),('243994647'),('243994654'),('243994662'),
('243994670'),('243994688'),('243994696'),('243994704'),('243994712'),
('243994720'),('243994738'),('243994746'),('243994753'),('243994761'),
('243994779'),('243994787'),('243994795'),('243994803'),('243994811'),
('243994829'),('243994837'),('243992450'),('243992468'),('243994845'),
('243994852'),('243994860'),('243994878'),('243994886'),('243994894'),
('243994902'),('243994910'),('243989324'),('243989332'),('243989340'),
('243989357'),('243989365'),('243989373'),('243989381'),('243989399'),
('243989407'),('243989415'),('243989423'),('243989431'),('243989449'),
('243989456'),('243989464'),('243989472'),('243989480'),('243989498'),
('243989506'),('243989514'),('243989522'),('243989530'),('243989548'),
('243989555'),('243989563'),('243989571'),('243989589'),('243989597'),
('243989605'),('243989613'),('243989621'),('243989639'),('243989647'),
('243989654'),('243989662'),('243994928'),('243994936'),('243994944'),
('243994951'),('243994969'),('243994977'),('243994985'),('243994993'),
('243995008'),('243995016'),('243995024'),('243995032'),('243995040'),
('243995057'),('243995065'),('243995073'),('243995081'),('243995099'),
('243995107'),('243995115'),('243995123'),('243995131'),('243995149'),
('243995156'),('243995164'),('243995172'),('243995180'),('243995198'),
('243995206'),('243995214'),('243995222'),('243995230'),('243995248'),
('243995255'),('243995263'),('243989670'),('243989688'),('243989696'),
('243989704'),('243989712'),('243989720'),('243989738'),('243989746'),
('243989753'),('243989761'),('243989779'),('243989787'),('243989795'),
('243989803'),('243989811'),('243989829'),('243989837'),('243989845'),
('243989852'),('243989860'),('243989878'),('243989886'),('243989894'),
('243989902'),('243989910'),('243989928'),('243989936'),('243989944'),
('243989951'),('243989969'),('243989977'),('243989985'),('243989993'),
('243992476'),('243992484'),('243992492'),('243990009'),('243990017'),
('243995271'),('243995289'),('243995297'),('243995305'),('243995313'),
('243995321'),('243995339'),('243995347'),('243995354'),('243995362'),
('243995370'),('243995388'),('243995396'),('243995404'),('243995412'),
('243995420'),('243995438'),('243995446'),('243995453'),('243995461'),
('243995479'),('243995487'),('243995495'),('243995503'),('243995511'),
('243995529'),('243995537'),('243995545'),('243995552'),('243995560'),
('243995578'),('243995586'),('243995594'),('243995602'),('243995610'),
('243992500'),('243992518'),('243992526'),('243992534'),('243992542'),
('243992559'),('243992567'),('243992575'),('243992583'),('243992591'),
('243992609'),('243992617'),('243992625'),('243992633'),('243992641'),
('243992658'),('243992666'),('243992674'),('243992682'),('243992690'),
('243992708'),('243992716'),('243992724'),('243992732'),('243992740'),
('243992757'),('243992765'),('243992773'),('243992781'),('243992799'),
('243992807'),('243992815'),('243987229'),('243987237'),('243987245'),
('243987252'),('243987260'),('243990025'),('243990033'),('243990041'),
('243990058'),('243990066'),('243990074'),('243990082'),('243990090'),
('243990108'),('243990116'),('243990124'),('243990132'),('243990140'),
('243990157'),('243990165'),('243990173'),('243990181'),('243990199'),
('243990207'),('243990215'),('243990223'),('243990231'),('243990249'),
('243990256'),('243990264'),('243990272'),('243990280'),('243990298'),
('243990306'),('243990314'),('243990322'),('243990330'),('243990348'),
('243990355'),('243990363'),('243995628'),('243995636'),('243987278'),
('243987286'),('243987294'),('243987302'),('243987310'),('243987328'),
('243987336'),('243987344'),('243987351'),('243987369'),('243987377'),
('243987385'),('243987393'),('243987401'),('243987419'),('243987427'),
('243987435'),('243987443'),('243987450'),('243987468'),('243987476'),
('243987484'),('243987492'),('243987500'),('243987518'),('243987526'),
('243987534'),('243987542'),('243987559'),('243987567'),('243992823'),
('243992831'),('243992849'),('243992856'),('243992864'),('243992872'),
('243992880'),('243995644'),('243995651'),('243995669'),('243995677'),
('243995685'),('243995693'),('243995701'),('243995719'),('243995727'),
('243995735'),('243995743'),('243995750'),('243995768'),('243995776'),
('243995784'),('243995792'),('243995800'),('243995818'),('243995826'),
('243995834'),('243995842'),('243995859'),('243995867'),('243995875'),
('243995883'),('243995891'),('243995909'),('243995917'),('243995925'),
('243995933'),('243995941'),('243995958'),('243995966'),('243990371'),
('243990389'),('243990397'),('243990405'),('243992898'),('243992906'),
('243992914'),('243992922'),('243992930'),('243992948'),('243992955'),
('243992963'),('243992971'),('243992989'),('243992997'),('243993003'),
('243993011'),('243993029'),('243993037'),('243993045'),('243993052'),
('243993060'),('243993078'),('243993086'),('243993094'),('243993102'),
('243993110'),('243993128'),('243993136'),('243993144'),('243993151'),
('243993169'),('243987575'),('243987583'),('243987591'),('243987609'),
('243987617'),('243987625'),('243987633'),('243987641'),('243987658'),
('243990413'),('243990421'),('243990439'),('243990447'),('243990454'),
('243990462'),('243990470'),('243990488'),('243990496'),('243990504'),
('243990512'),('243990520'),('243990538'),('243990546'),('243990553'),
('243990561'),('243990579'),('243990587'),('243990595'),('243990603'),
('243990611'),('243990629'),('243990637'),('243990645'),('243990652'),
('243990660'),('243990678'),('243990686'),('243990694'),('243990702'),
('243990710'),('243995974'),('243995982'),('243995990'),('243996006'),
('243996014'),('243996022'),('243987666'),('243987674'),('243987682'),
('243987690'),('243987708'),('243987716'),('243987724'),('243987732'),
('243987740'),('243987757'),('243987765'),('243987773'),('243987781'),
('243987799'),('243987807'),('243987815'),('243987823'),('243987831'),
('243987849'),('243987856'),('243987864'),('243987872'),('243987880'),
('243987898'),('243987906'),('243987914'),('243993177'),('243993185'),
('243993193'),('243993201'),('243993219'),('243993227'),('243993235'),
('243993243'),('243993250'),('243993268'),('243993276'),('243996030'),
('243996048'),('243996055'),('243996063'),('243996071'),('243996089'),
('243996097'),('243996105'),('243996113'),('243996121'),('243996139'),
('243996147'),('243996154'),('243996162'),('243996170'),('243996188'),
('243996196'),('243996204'),('243996212'),('243996220'),('243996238'),
('243996246'),('243996253'),('243996261'),('243996279'),('243996287'),
('243996295'),('243996303'),('243996311'),('243990728'),('243990736'),
('243990744'),('243990751'),('243990769'),('243990777'),('243990785'),
('243990793'),('243993284'),('243993292'),('243993300'),('243993318'),
('243993326'),('243993334'),('243993342'),('243993359'),('243993367'),
('243993375'),('243993383'),('243993391'),('243993409'),('243993417'),
('243993425'),('243993433'),('243993441'),('243993458'),('243993466'),
('243993474'),('243993482'),('243993490'),('243993508'),('243993516'),
('243987922'),('243987930'),('243987948'),('243987955'),('243987963'),
('243987971'),('243987989'),('243987997'),('243988003'),('243988011'),
('243988029'),('243988037'),('243988045'),('243990801'),('243990819'),
('243990827'),('243990835'),('243990843'),('243990850'),('243990868'),
('243990876'),('243990884'),('243990892'),('243990900'),('243990918'),
('243990926'),('243990934'),('243990942'),('243990959'),('243990967'),
('243990975'),('243990983'),('243990991'),('243991007'),('243991015'),
('243991023'),('243991031'),('243991049'),('243991056'),('243991064'),
('243996329'),('243996337'),('243996345'),('243996352'),('243996360'),
('243996378'),('243996386'),('243996394'),('243996402'),('243996410'),
('243988052'),('243988060'),('243988078'),('243988086'),('243988094'),
('243988102'),('243988110'),('243988128'),('243988136'),('243988144'),
('243988151'),('243988169'),('243988177'),('243988185'),('243988193'),
('243988201'),('243988219'),('243988227'),('243988235'),('243988243'),
('243988250'),('243988268'),('243993524'),('243993532'),('243993540'),
('243993557'),('243993565'),('243993573'),('243993581'),('243993599'),
('243993607'),('243993615'),('243993623'),('243993631'),('243993649'),
('243993656'),('243993664'),('243996428'),('243996436'),('243996444'),
('243996451'),('243996469'),('243996477'),('243996485'),('243996493'),
('243996501'),('243996519'),('243996527'),('243996535'),('243996543'),
('243996550'),('243996568'),('243996576'),('243996584'),('243996592'),
('243996600'),('243996618'),('243996626'),('243996634'),('243996642'),
('243996659'),('243996667'),('243991072'),('243991080'),('243991098'),
('243991106'),('243991114'),('243991122'),('243991130'),('243991148'),
('243991155'),('243991163'),('243991171'),('243991189'),('243993672'),
('243993680'),('243993698'),('243993706'),('243993714'),('243993722'),
('243993730'),('243993748'),('243993755'),('243993763'),('243993771'),
('243993789'),('243993797'),('243993805'),('243993813'),('243993821'),
('243993839'),('243993847'),('243993854'),('243993862'),('243988276'),
('243988284'),('243988292'),('243988300'),('243988318'),('243988326'),
('243988334'),('243988342'),('243988359'),('243988367'),('243988375'),
('243988383'),('243988391'),('243988409'),('243988417'),('243988425'),
('243988433'),('243991197'),('243991205'),('243991213'),('243991221'),
('243991239'),('243991247'),('243991254'),('243991262'),('243991270'),
('243991288'),('243991296'),('243991304'),('243991312'),('243991320'),
('243991338'),('243991346'),('243991353'),('243991361'),('243991379'),
('243991387'),('243991395'),('243991403'),('243991411'),('243996675'),
('243996683'),('243996691'),('243996709'),('243996717'),('243996725'),
('243996733'),('243996741'),('243996758'),('243996766'),('243996774'),
('243996782'),('243996790'),('243996808'),('243988441'),('243988458'),
('243988466'),('243988474'),('243988482'),('243988490'),('243988508'),
('243988516'),('243988524'),('243988532'),('243988540'),('243988557'),
('243988565'),('243988573'),('243988581'),('243988599'),('243988607'),
('243988615'),('243993870'),('243993888'),('243993896'),('243993904'),
('243993912'),('243993920'),('243993938'),('243993946'),('243993953'),
('243993961'),('243993979'),('243993987'),('243993995'),('243994001'),
('243994019'),('243994027'),('243994035'),('243994043'),('243994050'),
('243996816'),('243996824'),('243996832'),('243996840'),('243996857'),
('243996865'),('243996873'),('243996881'),('243996899'),('243996907'),
('243996915'),('243996923'),('243996931'),('243996949'),('243996956'),
('243996964'),('243996972'),('243996980'),('243996998'),('243997004'),
('243997012'),('243991429'),('243991437'),('243991445'),('243991452'),
('243991460'),('243991478'),('243991486'),('243991494'),('243991502'),
('243991528'),('243991544'),('243991551'),('990004491'),('990004517'),
('243997244'),('990004483'),('994000354'),('994000362'),('994000388'),
('994000396'),('994000313'),('994000461'),('994000479'),('994000487'),
('994000297'),('994000305'),('994000321'),('994000347'),('994000404'),
('994000495'),('994000370'),('994000438'),('994000412'),('994000339'),
('994000420'),('994000453'),('970001418'),('970001426'),('345476576'),
('970001434'),('970001442'),('970001475'),('244000261'),('244000303'),
('970001400'),('990004814'),('990005290'),('990004830'),('990004848'),
('990004855'),('990004863'),('990004921'),('990004939'),('990004947'),
('990004954'),('990004962'),('990004970'),('990004988'),('990004996'),
('990005019'),('990005027'),('990005035'),('990005043'),('990005050'),
('990005068'),('990005076'),('990005084'),('990005092'),('990005118'),
('990005126'),('990005134'),('990005142'),('990005159'),('990005167'),
('990005175'),('990005183'),('990005191'),('990005217'),('990005225'),
('990005233'),('990005241'),('990005258'),('990005266'),('990005274'),
('990005282'),('990004822'),('990000184'),('990000192'),('994000545'),
('994000560'),('994000610'),('994000636'),('994000644'),('990000606'),
('994000701'),('990004806'),('990005001'),('990009029'),('970001491'),
('994000602'),('994000685'),('994000693'),('994000719'),('994000578'),
('994000727'),('990004905'),('990000507'),('970001483'),('994000511'),
('990005209'),('990000408'),('994000529'),('994000552'),('990004608'),
('990005100'),('990000101'),('990000903'),('990001000'),('990000309'),
('994000628'),('994000669'),('994000735'),('990004509'),('990000200'),
('990000804'),('990009011'),('994000586'),('243991510'),('243991536'),
('243991569'),('243991577'),('805360021'),('806817250'),('811008242'),
('970001384'),('970001392'),('970001459'),('970001467'),('970011524'),
('970011599'),('989999925'),('990004475'),('993000116'),('994000172'),
('994000180'),('994000206'),('994000255'),('994000446'),('994000503'),
('994000537'),('994000594'),('994000651'),('993000207'),('993000132'),
('993000223'),('993000231'),('994000677'),('993000124'),('993000157'),
('993000140'),('993000165'),('993000173'),('993000181'),('993000215'),
('993000199'),('970011532'),('989999917'),('994000131'),('807840335');

-- Asegurar que todos los membership_number tengan 11 caracteres (pad con ceros a la izquierda)
UPDATE #cts_test_prod
SET membership_number = LPAD(membership_number, 11, '0')
WHERE LEN(membership_number) < 11;
-- ============================================================================
-- PASO 08: PUNTOS TIER - Acumulación tier por año (pivoteo 2023-2026)
-- ============================================================================
DROP TABLE IF EXISTS #acc_union;
CREATE TEMP TABLE #acc_union AS
SELECT membership_number, transaction_date, tier_kms
FROM #air_act
UNION ALL
SELECT membership_number, transaction_date, tier_kms
FROM #nair_act;

DROP TABLE IF EXISTS #tier_anio;
CREATE TEMP TABLE #tier_anio AS
SELECT 
    membership_number,
    SUM(CASE WHEN EXTRACT(YEAR FROM transaction_date) = 2023 THEN tier_kms ELSE 0 END) AS tier_2023,
    SUM(CASE WHEN EXTRACT(YEAR FROM transaction_date) = 2024 THEN tier_kms ELSE 0 END) AS tier_2024,
    SUM(CASE WHEN EXTRACT(YEAR FROM transaction_date) = 2025 THEN tier_kms ELSE 0 END) AS tier_2025,
    SUM(CASE WHEN EXTRACT(YEAR FROM transaction_date) = 2026 THEN tier_kms ELSE 0 END) AS tier_2026
FROM #acc_union
WHERE EXTRACT(YEAR FROM transaction_date) >= 2023
GROUP BY membership_number;

-- ============================================================================
-- PASO 09: CARD HISTORY - Obtener tier actual del socio (último registro)
-- ============================================================================
DROP TABLE IF EXISTS #card;
CREATE TEMP TABLE #card AS
SELECT 
    membership_number,
    tier_code,
    CASE
        WHEN tier_code = 'CPTPLUS' THEN 'CABALLERO AGUILA'
        WHEN tier_code = 'CPTITAN' THEN 'TITANIUM'
        WHEN tier_code IN ('CPPLAT','CPP06','CPP12') THEN 'PLATINUM'
        WHEN tier_code IN ('CPGOLD','CPG06','CPG12','CPGOLDC') THEN 'GOLD'
        WHEN tier_code = 'CPSILVER' THEN 'SILVER'
        WHEN tier_code IN ('CPCLASS','COMCLASS','CPSTAFF','SKPCLASS','UNICLASS','') THEN 'CLASSIC'
        ELSE tier_code
    END AS tier
FROM (
    SELECT 
        membership_number,
        tier_code,
        ROW_NUMBER() OVER (PARTITION BY membership_number ORDER BY seq_no DESC) AS rn
    FROM ldz_cust_eng.ldz_card_history
) sub
WHERE rn = 1;

-- ============================================================================
-- PASO 10: SOCIOS FILTRO - Cruce principal excluyendo socios de alto valor
-- ============================================================================
DROP TABLE IF EXISTS #socios_filtro;
CREATE TEMP TABLE #socios_filtro AS
SELECT 
    t1.membership_number,
    t1.dob::DATE AS dob,
    EXTRACT(YEAR FROM t1.dob::DATE) AS year_dob,
    t1.first_name,
    t1.lastname,
    t1.initials,
    t1.gender,
    t1.country_code,
    t1.email,
    t1.join_date_ AS join_date,
    t1.media_code,
    t1.statement_balance,
    t1.tier_code,
    c.tier,
    ta.tier_2023,
    ta.tier_2024,
    ta.tier_2025,
    ta.tier_2026
FROM ldz_cust_eng.ldz_adq_names_ls t1
LEFT JOIN #tier_anio ta
    ON t1.membership_number = ta.membership_number
LEFT JOIN #card c
    ON t1.membership_number = c.membership_number
WHERE t1.membership_number NOT IN (SELECT membership_number FROM #mtp)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #cobrand)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #legal)
  AND t1.membership_number NOT IN (SELECT active_card_no FROM #family_pool)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #cts_test_prod)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #desaf)
  AND t1.membership_number NOT IN (SELECT membership_number FROM #socios_24m)
  AND c.tier = 'CLASSIC'
ORDER BY t1.membership_number, t1.join_date_;

-- ============================================================================
-- PASO 11: ACUMULACIÓN Y REDENCIÓN - Última actividad por socio
-- ============================================================================

-- Flag de pertenencia a depuración
DROP TABLE IF EXISTS #data_flag;
CREATE TEMP TABLE #data_flag AS
SELECT 
    a.*,
    b.join_date,
    CASE
        WHEN b.membership_number IS NOT NULL THEN 'Cuentas_filtro'
        ELSE 'Cuentas_sin_filtro'
    END AS flag
FROM ldz_cust_eng.ldz_adq_names_ls a
LEFT JOIN #socios_filtro b
    ON a.membership_number = b.membership_number;

-- Última fecha de acumulación
DROP TABLE IF EXISTS #ultima_acc;
CREATE TEMP TABLE #ultima_acc AS
SELECT 
    membership_number,
    MAX(activity_date) AS fecha_ultima_acc
FROM (
    SELECT membership_number, activity_date FROM #air_act WHERE reward_kms > 0
    UNION ALL
    SELECT membership_number, activity_date FROM #nair_act WHERE reward_kms > 0
) acc_union
GROUP BY membership_number;

-- Última fecha de redención
DROP TABLE IF EXISTS #ultima_rwd;
CREATE TEMP TABLE #ultima_rwd AS
SELECT 
    membership_number,
    MAX(transaction_date) AS fecha_ultima_rwd
FROM #rewards_txs
WHERE unit_kms < 0
GROUP BY membership_number;

-- Cruce de actividad
DROP TABLE IF EXISTS #acc_rdn;
CREATE TEMP TABLE #acc_rdn AS
SELECT 
    g.*,
    a.fecha_ultima_acc,
    r.fecha_ultima_rwd,
    -- Fecha de última actividad (la más reciente entre acumulación y redención)
    CASE 
        WHEN a.fecha_ultima_acc IS NOT NULL AND r.fecha_ultima_rwd IS NOT NULL 
            THEN GREATEST(a.fecha_ultima_acc, r.fecha_ultima_rwd)
        ELSE NULL
    END AS fecha_ultima_actividad,
    -- Días de inactividad desde hoy
    CASE 
        WHEN a.fecha_ultima_acc IS NOT NULL AND r.fecha_ultima_rwd IS NOT NULL 
            THEN DATEDIFF(DAY, GREATEST(a.fecha_ultima_acc, r.fecha_ultima_rwd), CURRENT_DATE)
        ELSE NULL
    END AS dias_inactividad
FROM #data_flag g
LEFT JOIN #ultima_acc a
    ON g.membership_number = a.membership_number
LEFT JOIN #ultima_rwd r
    ON g.membership_number = r.membership_number;

-- ============================================================================
-- PASO 12: BANDERAS DE DEPURACIÓN
-- ============================================================================

-- Puntos tier últimos 3 años
DROP TABLE IF EXISTS #tier_3anios;
CREATE TEMP TABLE #tier_3anios AS
SELECT 
    membership_number,
    SUM(tier_kms) AS tier_kms_3a
FROM (
    SELECT membership_number, tier_kms, transaction_date FROM #air_act
    WHERE tier_kms > 0
      AND transaction_date >= DATEADD(YEAR, -3, CURRENT_DATE)
    UNION ALL
    SELECT membership_number, tier_kms, transaction_date FROM #nair_act
    WHERE tier_kms > 0
      AND transaction_date >= DATEADD(YEAR, -3, CURRENT_DATE)
) t
GROUP BY membership_number;

-- Tabla principal con banderas
DROP TABLE IF EXISTS #depuracion_flags;
CREATE TEMP TABLE #depuracion_flags AS
SELECT 
    da.membership_number,
    da.join_date,
    da.statement_balance,
    da.flag,
    gr.balance,
    gr.status_cris,
    gr.email,
    da.fecha_ultima_acc,
    da.fecha_ultima_rwd,
    da.fecha_ultima_actividad,
    da.dias_inactividad,
    COALESCE(t3.tier_kms_3a, 0) AS tier_kms_3a,

    -- BANDERA 1: Dormido (balance=0, sin acumulación ni redención)
    CASE 
        WHEN gr.balance = 0 
             AND da.fecha_ultima_acc IS NULL 
             AND da.fecha_ultima_rwd IS NULL 
        THEN 1
        WHEN gr.balance <> 0 
             OR da.fecha_ultima_acc IS NOT NULL 
             OR da.fecha_ultima_rwd IS NOT NULL 
        THEN 0
        ELSE NULL
    END AS flag_dormido,

    -- FLAG COMUNICABLE
    CASE 
        WHEN gr.ind_activo_cris = 1 
             AND ind_socio_prueba = 0 
             AND ind_staff = 0 
             AND ind_unsuscribe = 0 
             AND ind_arco = 0 
             AND ind_email_valido = 1 
             AND ind_no_comunicacion = 0
        THEN 1
        ELSE 0
    END AS flag_comun,

    -- BANDERA 2: Sin tier últimos 3 años
    CASE 
        WHEN t3.membership_number IS NOT NULL THEN 0
        ELSE 1
    END AS flag_sin_tier,

    -- BANDERA 3: Solo acumulación (balance=1, tiene acum, no tiene redención)
    CASE 
        WHEN gr.balance = 1 
             AND da.fecha_ultima_acc IS NOT NULL 
             AND da.fecha_ultima_rwd IS NULL 
        THEN 1
        ELSE 0
    END AS flag_solo_acum,

    -- BANDERA 4: Actividad en últimos 12 meses (acumulación o redención)
    CASE 
        WHEN (da.fecha_ultima_acc >= DATEADD(MONTH, -12, CURRENT_DATE)
              OR da.fecha_ultima_rwd >= DATEADD(MONTH, -12, CURRENT_DATE))
        THEN 1
        ELSE 0
    END AS flag_sin_filtros,

    -- BANDERA 5: Excluidos 24m (se unieron en últimos 24m)
    CASE 
        WHEN e24.membership_number IS NOT NULL THEN 1
        ELSE 0
    END AS flag_excluido_24m,

    -- BANDERA 6: Balance bajo (<3000 puntos)
    CASE 
        WHEN gr.balance >= 3000 THEN 0
        ELSE 1
    END AS flag_balance_bajo

FROM #acc_rdn da
LEFT JOIN ldz_cust_eng.ldz_golden_record gr
    ON da.membership_number = gr.membership_number
LEFT JOIN #tier_3anios t3
    ON da.membership_number = t3.membership_number
LEFT JOIN #socios_24m e24
    ON da.membership_number = e24.membership_number;

-- ============================================================================
-- PASO 13: FUTUROS VUELOS - Socios con boletos futuros (excluir de depuración)
-- ============================================================================
DROP TABLE IF EXISTS #flight_fut;
CREATE TEMP TABLE #flight_fut AS
WITH coupon AS (
    SELECT 
        pnrlocatorid,
        pnrcreatedate::DATE AS pnrcreatedate,
        primarydocnbr,
        servicestartcity, 
        serviceendcity,
        servicestartdate::DATE AS servicestartdate,
        frequenttravelernbr, 
        vendorcode
    FROM ldz_cust_eng.sabre_tkt_coupon_cleaning
    WHERE servicestartdate > CURRENT_DATE
      AND servicestartdate <= DATEADD(MONTH, 11, CURRENT_DATE)
),
ticket AS (
    SELECT 
        dt_pnrcreatedate, 
        txt_pnrlocatorid, 
        txt_primarydocnbr,
        txt_customerfullname,
        txt_pnrkey_id 
    FROM mdz_cust_eng.mdz_masters_ressuptktpax_tr
    WHERE txt_doctypecode = 'TKT'
      AND txt_docstatuscode IN ('A', 'E')
),
uniid AS (
    SELECT 
        txt_pnrlocatorid,
        txt_pnrkey_id,
        dt_pnrcreatedate,
        num_uniid
    FROM mdz_cust_eng.mdz_cdb_c_uniid_pnr_tr
),
uni_tick AS (
    SELECT 
        c.pnrlocatorid,
        c.pnrcreatedate,
        c.primarydocnbr,
        c.servicestartcity, 
        c.serviceendcity,
        c.servicestartdate,
        c.frequenttravelernbr, 
        c.vendorcode,
        t.txt_customerfullname,
        t.txt_pnrkey_id,
        u.num_uniid
    FROM coupon c
    INNER JOIN ticket t 
        ON c.pnrlocatorid = t.txt_pnrlocatorid
        AND c.pnrcreatedate = t.dt_pnrcreatedate
        AND c.primarydocnbr = t.txt_primarydocnbr
    INNER JOIN uniid u 
        ON t.txt_pnrkey_id = u.txt_pnrkey_id
),
customer AS (
    SELECT 
        ut.*, 
        c360.txt_ftn1 
    FROM uni_tick ut
    INNER JOIN mdz_cust_eng.mdz_cdb_customer360_tr_full c360
        ON ut.num_uniid = c360.num_uniid_id
)
-- Membresías por FTN (loyalty number)
SELECT DISTINCT txt_ftn1 AS membership_number 
FROM customer
WHERE txt_ftn1 IS NOT NULL

UNION

-- Membresías por frequent traveler number con código AM
SELECT DISTINCT LPAD(frequenttravelernbr::VARCHAR, 11, '0') AS membership_number 
FROM customer
WHERE frequenttravelernbr IS NOT NULL
  AND vendorcode = 'AM';

-- ============================================================================
-- PASO 14: UNIÓN BANDERAS + VUELOS FUTUROS (resultado final con flag vuelos)
-- ============================================================================
DROP TABLE IF EXISTS #depuracion_flags_v2;
CREATE TEMP TABLE #depuracion_flags_v2 AS
SELECT 
    df.*,
    -- BANDERA 7: Socios con vuelos futuros
    CASE 
        WHEN ff.membership_number IS NOT NULL THEN 1
        ELSE 0
    END AS flag_vuelo_fut
FROM #depuracion_flags df
LEFT JOIN #flight_fut ff
    ON df.membership_number = ff.membership_number;

-- ============================================================================
-- PASO 15: HISTOGRAMA - Segmentación final para análisis
-- ============================================================================
DROP TABLE IF EXISTS #universo_final;
CREATE TEMP TABLE #universo_final AS
SELECT 
    membership_number, 
    balance, 
    flag_sin_tier,
    join_date
FROM #depuracion_flags_v2
WHERE flag = 'Cuentas_filtro' 
  AND status_cris = 'ACT' 
  AND flag_dormido = 0 
  AND flag_vuelo_fut = 0;

-- Resultado: Histograma de socios por movimiento y rango de balance
SELECT 
    flag_sin_tier,
    CASE 
        WHEN DATEDIFF(MONTH, join_date::DATE, CURRENT_DATE) > 36 THEN '36+'
        WHEN DATEDIFF(MONTH, join_date::DATE, CURRENT_DATE) > 24 THEN '24M'
        WHEN DATEDIFF(MONTH, join_date::DATE, CURRENT_DATE) > 12 THEN '12M'
        ELSE 'SIN TXS'
    END AS flag_movimiento,
    CASE
        WHEN balance = 0 THEN '0'
        WHEN balance BETWEEN 1 AND 500 THEN '0001 - 0500'
        WHEN balance BETWEEN 501 AND 1000 THEN '0501 - 1000'
        WHEN balance BETWEEN 1001 AND 1500 THEN '1001 - 1500'
        WHEN balance BETWEEN 1501 AND 2000 THEN '1501 - 2000'
        WHEN balance BETWEEN 2001 AND 2500 THEN '2001 - 2500'
        WHEN balance BETWEEN 2501 AND 2999 THEN '2501 - 2999'
        ELSE '3000+'
    END AS rango_balance,
    COUNT(*) AS socios
FROM #universo_final
GROUP BY 1, 2, 3
ORDER BY flag_sin_tier, flag_movimiento, rango_balance;


