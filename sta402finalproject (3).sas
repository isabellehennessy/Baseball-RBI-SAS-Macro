/* Please change the folder path on the right-hand side of the statement
   below to the path where your course-section subfolders are located. */

%let path = M:\sta402finalproject;

/****************************************************************************
STA 402 Final Project

Author: Isabelle Hennessy

Date: 12/08/2026

Task: Given a year and player name, produce a graphical summary analysis of 
the runs batted in (RBI) of that player for that year. Include separate 
breakdowns of this statistic by month and opposing team.

Data: Retrosheet play-by-play files. Each season is one zip file containing:
	- TEAMyyyy: one line per team (team code, league, city, name)
	- yyyyTTT.EVN/EVA: event file for each home team
	- TTTyyyy.ROS: roster for each team including id, last, first, bats,
	  throws, team, position

Macros:
	%player_rbi(year=, first=, last=)
	- Main macro that reads the season, finds the player, counts RBI on
	  every play, and makes all tables and graphs. 
	- year = four-digit season, e.g. 2024
	- first = player's first name, e.g. Elly (not case sensitive)
	- last = player's last name, e.g. De La Cruz (not case sensitive)

	%rbi_breakdown(byvar=, bylabel=, chart=, order=, fmt=)
	- Called by %player_rbi and makes one table and one bar chart of RBI
	  grouped by a variable (month or opposing team), with a dashed
	  reference line at the season average.
	- byvar = variable to group by (month or teamname)
	- bylabel = label for tables and graphs (Month or Opponent)
	- chart = vbar (vertical bars) or hbar (horizontal bars)
	- order = sort order for the table and bars (month, or RBI desc)
	- fmt = optional format for byvar, e.g. monthfmt.

How to run (Method 1): 
	1. Change the %let path above to the folder with the zip files
	2. Run the entire file. This compiles the macros. No output is 
	   made until the macro is called.
	3. In a new SAS Editor window, call %player_rbi with a year and
	   player name. To create the output shown in the report, run:
		   %player_rbi(year=2024, first=Elly, last=De La Cruz);

Output (also saved as RBI_lastyear.rtf in the same folder):
	- Summary table (games, plate appearances, RBI, RBI per game)
	- Table and bar chart of RBI by month, with season average line
	- Table and bar chart of RBI by opposing team (full team names, sorted
	  from most to fewest RBI), with season average line
	- Line chart of cumulative RBI across the season, with a dashed line 
	  showing the pace of his season average

****************************************************************************/

/* base running play codes: these are not plate appearances, and runs that
   score on them are not RBI 
   SB = stolen base CS = caught stealing PO = pickoff
   WP = wild pitch  PB = passed ball     BK = balk 
   DI = defensive indifference           OA = other runner advance
   Stored once here so the list is not repeated in the code */
%let running = 'SB', 'CS', 'PO', 'WP', 'PB', 'BK', 'DI', 'OA';

/* the month is stored as a number (3 = March, 10 = October). This format
   shows the month name in the tables and graphs instead. */
proc format;
	value monthfmt 3 = 'March' 4 = 'April' 5 = 'May' 6 = 'June' 
				   7 = 'July' 8 = 'August' 9 = 'September' 10 = 'October';
run;

/* MACRO %rbi_breakdown: 
   Makes one table and one bar chart of RBI grouped by month or by
   opposing team, with a dashed reference line at the season average. 
   Uses the data set PLAYER and the macro variables &first, &last, and
   &year, which are created by %player_rbi before this macro is called. */
%macro rbi_breakdown(byvar =, bylabel =, chart =, order =, fmt =);

/* one row per group (each month or opponent) with the number of 
   games he played and his total RBI. count(distinct game) counts each
   game once even though a game has many plays. The rows are sorted by
   &order: month for calendar order, or RBI desc for most to fewest RBI. */
proc sql;
	create table by_&byvar as
		select &byvar label = "&bylabel", count(distinct game) as Games,
		sum(rbi) as RBI
		from player
		group by &byvar
		order by &order;
quit;

/* season average RBI per group = total RBI / number of groups
   (e.g. 76 RBI / 7 months = 10.9). Total is a running sum of RBI and
   _n_ is the row number, so on the last row total / _n_ is the average. 
   It is saved in macro variable &avg for the reference line. */
data _null_;
	set by_&byvar end = last;
	total + rbi;
	if last then call symputx("avg", round(total / _n_, 0.1));
run;

/* Print the table, with month names if a format was given */
title "RBI by &bylabel for &first &last in &year";
proc print data = by_&byvar noobs label;
	format &byvar &fmt;
run;

/* The opponent chart has 29 bars, so make it taller (6 inches) so
   every team name fits. The month chart keeps the default size. */
%if &chart = hbar %then %do; 
	ods graphics / height = 6in;
%end;

/* Bar chart of RBI with the value printed on each bar (datalabel) and a
   dashed reference line at the season average (refline).
   - hbar (opponents): horizontal bars sorted from most to fewest RBI
     (categoryorder = respdesc). fitpolicy = none and a smaller font
     make SAS show every team name instead of skipping some
   - vbar (months): vertical bars in calendar order  */
proc sgplot data=by_&byvar;
	%if &chart = hbar %then %do;
		hbar &byvar / response = RBI datalabel categoryorder = respdesc;
		refline &avg / axis = x lineattrs = (pattern = dash)
			label = "Season average (&avg)" labelloc = inside;
		xaxis label = "Runs Batted In";
		yaxis label = "&bylabel" fitpolicy = none valueattrs =
		(size = 7);
	%end;
	%else %do;
		vbar &byvar / response = RBI datalabel;
		refline &avg /axis = y lineattrs = (pattern = dash)
			label = "Season average (&avg)";
		xaxis label = "&bylabel";
		yaxis label = "Runs Batted In";
	%end;
	format &byvar &fmt;
run;

/* Set the graph size back to the default for the next graph */
ods graphics / reset;

%mend rbi_breakdown;

/* MACRO %player_rbi (main macro)
   Given a year and a player's first and last name, reads that season's
   play-by-play files, counts the player's RBI on every play, and makes
   the summary table, the month and opponent breakdowns, and the
   cumulative RBI graph. */
%macro player_rbi(year =, first =, last =);

/* STEP 1: Team file
   Each line is one team, e.g. CIN,N,Cincinnati,Reds
   (team code, league, city, nickname). This step:
   - keeps the full team name (e.g. Cincinnati Reds) for the opponent
	 table and graph
   - builds the file names of each team's event file and roster file
     and saves them in macro variables file1, file2, ... and ros1,
	 ros2, ... so the loops below can read every team
   - counts the teams and saves the number in &nfiles*/
filename teams zip "&path\&year.eve.zip" member = "TEAM&year";

data teams;
	infile teams dsd;
	length team $3 league $1 city $40 nickname $40 teamname $60;
	input team $ league $ city $ nickname $;
	if team not in ('ALS', 'NLS'); /* skip All-Star teams */
	teamname = trim(city)||' '||nickname;
	n + 1;
	/* event file, (2024CIN.EVN) */
	call symputx("file"||compress(n), "&year"||team||".EV"||league);
	/* roster file, (CIN2024.ROS) */
	call symputx("ros"||compress(n), team||"&year"||".ROS");
	call symputx("nfiles", n);
	keep team teamname;
run;

/* STEP 2: Find the player's ID
   Plays list the batter by an 8-character Retrosheet ID (e.g. delae003),
   not by name, so read every team's roster and look up the ID that
   matches the first and last name the user gave */
%do i=1 %to &nfiles;
	filename roster zip "&path\&year.eve.zip" member = "&&ros&i";

	data roster&i;
		infile roster dsd;
		length id $8 lastname $30 firstname $30;
		input id $ lastname $ firstname $;
	run;
%end;

/* Stack all rosters and keep the rows that match the name. Upcase makes
   the match work no matter how the user capitalizes the name */
data match;
	set roster1-roster&nfiles;
	if upcase(lastname) = upcase("&last") and
	   upcase(firstname) = upcase("&first");
run;

/* Save the ID in macro variable &player_id. A traded player appears on
   two rosters with the same ID, so only the first row is used */
data _null_;
	set match;
	if _n_ = 1 then call symputx("player_id", id);
run;

/* STEP 3: Read every play and count RBI
   Each team's event file has one line per record. This step keeps one
   row per play with the game, date, month, opponent, batter, whether it
   was a plate appearance, and how many RBI the batter got on it */
%do i=1 %to &nfiles;
	filename events zip "&path\&year.eve.zip" member = "&&file&i";

	data plays&i;
		/* Read each whole line, since the lines have different lengths
		   and different number of fields */
		infile events length = linelength;
		length line $200 type $4 game $12 hometeam visteam opp $3
			half $1 batter $8 play event adv runner $100 playtype $40;
		input line $varying200. linelength;

		/* Game information is on earlier lines than the plays, so keep
		   it from line to line until the next game starts */
		retain game hometeam visteam month date;

		/* The first item on each line is the record type: id, info,
		   play, sub, etc. */
		type = scan(line, 1, ',');

		/* a new game starts, e.g. id,CIN202403280
			home team = CIN, year = 2024, month = 03, day = 28 */
		if type = 'id' then do;	
			game = scan(line, 2, ',');
			hometeam = substr(game, 1, 3);
			month = input(substr(game, 8, 2), 2.);
			date = input(substr(game, 4, 8), yymmdd8.);
		end;

		/* visiting team, e.g. info,visteam,WAS */
		if type = 'info' and scan(line, 2, ',') = 'visteam' then
			visteam = scan(line, 3, ',');

		if type = 'play'; /* keep only plays */

		/* example line from Reds 2024 EVN file
		play,8,1,delae003,01,CX,S7/G6S.3-H;1-3
		3rd item: 0 = visiting team batting, 1 = home team batting */
		half = scan(line, 3, ',');
		batter = scan(line, 4, ',');
		if half = '0' then opp = hometeam;
		else opp = visteam;
		
		/* the play is the last item on the line */
		play = scan(line, countw(line, ','), ',');
		if index(play, 'NP') then delete; /* NP = no play */

		/* split the play into parts. play looks like S7/G6S.3-H;1-3
		event = S7/G6S is what the batter did (single)
		adv = 3-H;1-3 is what the runners did (runner on 3rd scores,
		runner on 1st goes to 3rd). -H is a run. */
		event = scan(play, 1, '.');
		adv = scan(play, 2, '.');
		playtype = scan(event, 1, '/');

		/* pa = 1 if the play is a plate appearance. Base running plays
		   (the codes in &running) are not plate appearances */
		pa = 1;
		if substr(playtype, 1, 2) in (&running) then pa = 0;

		/* norbi = 1 if runs on this play do not count as RBI: base 
		   running plays, double plays, or combined plays like K+WP 
		   (strikeout plus wild pitch) */
		norbi = 0;
		if pa = 0 then norbi = 1;
		if index(event, 'GDP') then norbi = 1;
		if index(playtype, '+') then norbi = 1;

		/* hr =1 for a home run, which is HR or H, but HP is hit by 
		   pitch, not a home run*/
		hr = 0;
		if substr(playtype, 1, 1) = 'H' and substr(playtype, 2, 1) ne 'P'
			then hr = 1;

		/* Count the RBI on the play. Each runner move is separated by
		   a semicolon, so loop through them. A move with -H is a run.
		   Retrosheet's markers come first: (RBI) means an RBI and
		   (NR) means no RBI. Otherwise no RBI if the play type does
		   not allow one, and the batter scoring himself (B-H) only
		   counts on a home run. Every other run is one RBI*/
		rbi = 0;
		do k=1 to countw(adv, ';');
			runner = scan(adv, k, ';');
			if index(runner, '-H') then do;
				if index(runner, '(RBI)') then rbi + 1;
				else if index(runner, '(NR)') then rbi + 0;
				else if norbi = 1 then rbi + 0;
				else if substr(runner, 1, 1) = 'B' and hr = 0 then
					rbi + 0;
				else rbi + 1;
			end;
		end;

		/* On a home run the batter also scores. Sometimes B-H is not
		   written, so add his own RBI here */
		if hr = 1 and not index(adv, 'B-H') then rbi +1;

		keep game date month opp batter play rbi pa;
	run;
%end;

/* STEP 4: Combine the teams and keep the player's plays */

/* Stack every team's plays into one data set for the whole season */
data season; 
	set plays1-plays&nfiles;
run;

/* Keep only the plays where the player was batting, and join the team
   file to add the opponent's full team name */
proc sql;
	create table player as
	select s.*, t.teamname
		from season as s, teams as t
		where s.batter = "&player_id" and s.opp = t.team
		order by s.date;
quit;

/* STEP 5: Tables and graphs
   All output is also saved to an RTF file in the project folder */

options nodate nonumber;
ods rtf file = "&path\RBI_&last.&year..rtf" style = journal bodytitle;

/* season totals: games he batted in, plate appearances, total RBI, 
   and RBI per game */
proc sql;
	create table totals as
	select count(distinct game) as Games,
		sum(pa) as PA label = 'Plate Appearances',
		sum(rbi) as RBI, 
		sum(rbi) / count(distinct game) as RBI_per_game
			label = 'RBI per Game' format = 4.2
		from player;
quit;

/* save RBI per game in &avg_game for the pace line in the cumulative
   graph */
data _null_;
	set totals;
	call symputx("avg_game", RBI_per_game);
run;

title "RBI for &first &last (&player_id) in &year";
proc print data = totals noobs label;
run;

/* RBI by month (calendar order) and by opposing team (most to fewest
   RBI), each with a table and a bar chart */
%rbi_breakdown(byvar = month, bylabel = Month, chart = vbar,
	order = month, fmt = monthfmt.)
%rbi_breakdown(byvar = teamname, bylabel = Opponent, chart = hbar, 
	order = RBI desc)

/* cumulative RBI through the season: first total his RBI for each game
   date (one row per game) */
proc sql;
	create table bygame as
	select date, sum(rbi) as RBI
		from player
		group by date
		order by date;
quit;

/* cum_rbi is the running total of RBI. gamenum counts the games, and
   pace is where he would be if he drove in his season average every
   game (games played x RBI per game) */
data bygame;
	set bygame;
	cum_rbi + rbi; 
	gamenum + 1;
	pace = gamenum * &avg_game;
	label cum_rbi = 'Actual RBI' pace = 'Season average pace';
run;

/* solid line = actual cumulative RBI, dashed line = season average
   pace. Above the dashed line means he was ahead of his average */
title "Cumulative RBI Through the Season for &first &last in &year";
proc sgplot data = bygame;
	series x = date y = cum_rbi;
	series x = date y = pace / lineattrs = (pattern = dash);
	format date mmddyy10.;
	xaxis label = 'Date';
	yaxis label = 'Cumulative RBI';
run;
title;

ods rtf close;

%mend player_rbi;

