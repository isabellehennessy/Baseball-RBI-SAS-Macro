# Baseball RBI SAS Macro

A SAS macro that takes a player's name and a year, then creates a graphical summary of their runs batted in (RBI) by month and opposing team.

The data has no RBI column, so the program reads every play of the season and works out the RBI from the play codes.

## Example: Elly De La Cruz, 2024

    %player_rbi(year=2024, first=Elly, last=De La Cruz);

| Games | Plate appearances | RBI | RBI per game |
| --- | --- | --- | --- |
| 160 | 696 | 76 | 0.48 |

The games, plate appearances, and RBI match his published 2024 statistics on MLB.com.

### RBI by month

![Bar chart of RBI by month](rbi_by_month.png)

His best month was April with 19 RBI. May was his weakest full month, with 5 RBI in the same number of games.

### RBI by opponent

![Bar chart of RBI by opposing team](rbi_by_opponent.png)

He drove in the most runs against Pittsburgh (10 RBI in 13 games), followed by Miami (8 RBI in only 7 games).

### Cumulative RBI

![Line chart of cumulative RBI through the season](cumulative_rbi.png)

He started ahead of his season average pace, slowed down in May, and caught back up at the end of the season.

## How it works

1. Reads the team, roster, and play-by-play files straight from the season's zip file
2. Looks up the player's Retrosheet ID from their name
3. Reads each play and counts RBI using baseball's scoring rules, such as no RBI on a wild pitch or a grounded-into-double-play
4. Creates the tables and graphs, and saves them to an RTF file

**SAS skills used:** macros, macro loops, DATA step text parsing, PROC SQL, PROC SGPLOT, PROC FORMAT, ODS RTF

## Files

- `SAS_player_rbi.sas`: the full SAS program
- `Term Project - Isabelle Hennessy.pdf`: the report, with all tables, graphs, and explanations
- `rbi_by_month.png`, `rbi_by_opponent.png`, `cumulative_rbi.png`: the example graphs

## How to run it

1. Download a season's play-by-play zip file from [Retrosheet](https://www.retrosheet.org), such as `2024eve.zip`.
2. In `SAS_player_rbi.sas`, change the `%let path` line to the folder with the zip file.
3. Run the whole file, then call `%player_rbi` with a year and player name.

## Data source

The information used here was obtained free of charge from and is copyrighted by Retrosheet. Interested parties may contact Retrosheet at www.retrosheet.org.

## Author

Isabelle Hennessy
