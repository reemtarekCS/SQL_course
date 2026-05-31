-- PART I: SCHOOL ANALYSIS
USE maven_advanced_sql;

-- 1. View the schools and school details tables
SELECT	*
FROM	schools;

SELECT	*
FROM	school_details;

-- 2. In each decade, how many schools were there that produced players?
SELECT floor(yearID/10)*10 AS yr, count(schoolID) AS NUM_SCHOOLS
FROM schools
GROUP BY yr
ORDER BY yr;

-- 3. What are the names of the top 5 schools that produced the most players?
SELECT  sd.name_full, count(sd.schoolID) AS PLAYERS
FROM	schools T LEFT JOIN school_details sd
ON		T.schoolID = sd.schoolID
GROUP BY sd.schoolID
ORDER BY PLAYERS DESC
LIMIT 5;


-- 4. For each decade, what were the names of the top 3 schools that produced the most players?
WITH t AS
(
SELECT FLOOR(yearID/10)*10 AS yr,
       sd.name_full,
       COUNT(*) AS players
FROM schools s
LEFT JOIN school_details sd
ON s.schoolID = sd.schoolID
GROUP BY yr, sd.name_full
)
SELECT *
FROM
(
SELECT *,
       DENSE_RANK() OVER(PARTITION BY yr ORDER BY players DESC) AS rn
FROM t
) r
WHERE rn <= 3
ORDER BY yr, players DESC;

-- PART II: SALARY ANALYSIS
-- 1. View the salaries table
SELECT	*
FROM	salaries;
-- 2. Return the top 20% of teams in terms of average annual spending

WITH t AS
(
SELECT teamID,
       AVG(salary) AS avg_salary
FROM salaries
GROUP BY teamID
)
SELECT *
FROM
(
SELECT teamID,
       NTILE(5) OVER(ORDER BY avg_salary DESC) AS quintile
FROM t
) r
WHERE quintile = 1;

-- 3. For each team, show the cumulative sum of spending over the years
SELECT  
    teamID,
    yearID,
    SUM(salary) OVER (
        PARTITION BY teamID 
        ORDER BY yearID
    ) AS cumulative_spending
FROM salaries;

-- 4. Return the first year that each team's cumulative spending surpassed 1 billion
WITH t AS
(
SELECT teamID,
       yearID,
       SUM(salary) OVER(PARTITION BY teamID ORDER BY yearID) AS cumulative_spending
FROM salaries
)
SELECT teamID,
       MIN(yearID) AS first_year_surpassed
FROM t
WHERE cumulative_spending > 1000000000
GROUP BY teamID;

-- PART III: PLAYER CAREER ANALYSIS
-- 1. View the players table and find the number of players in the table
SELECT	*
FROM	players;

SELECT	COUNT(playerID)
FROM	players;

-- 2. For each player, calculate their age at their first game, their last game, and their career length (all in years). Sort from longest career to shortest career.
SELECT  
    nameGiven,
    (YEAR(debut) - birthYear) AS age_at_debut,
    (YEAR(finalGame) - birthYear) AS age_at_final_game,
    (YEAR(finalGame) - YEAR(debut)) AS career_length
FROM players
ORDER BY career_length DESC;

-- 3. What team did each player play on for their starting and ending years?
WITH t AS
(
SELECT playerID,
       teamID,
       ROW_NUMBER() OVER(PARTITION BY playerID ORDER BY yearID) AS start_rn,
       ROW_NUMBER() OVER(PARTITION BY playerID ORDER BY yearID DESC) AS end_rn
FROM salaries
)
SELECT s.playerID,
       s.teamID AS start_team,
       e.teamID AS end_team
FROM t s
JOIN t e
ON s.playerID = e.playerID
WHERE s.start_rn = 1
AND e.end_rn = 1;

-- 4. How many players started and ended on the same team and also played for over a decade?
WITH career_teams AS
(
    SELECT
        playerID,
        teamID,
        yearID,
        ROW_NUMBER() OVER (
            PARTITION BY playerID
            ORDER BY yearID
        ) AS start_rn,
        ROW_NUMBER() OVER (
            PARTITION BY playerID
            ORDER BY yearID DESC
        ) AS end_rn
    FROM salaries
),
start_teams AS
(
    SELECT
        playerID,
        teamID AS start_team
    FROM career_teams
    WHERE start_rn = 1
),
end_teams AS
(
    SELECT
        playerID,
        teamID AS end_team
    FROM career_teams
    WHERE end_rn = 1
),
career_info AS
(
    SELECT
        playerID,
        YEAR(finalGame) - YEAR(debut) AS career_length
    FROM players
)
SELECT COUNT(*) AS players_count
FROM start_teams s
JOIN end_teams e
    ON s.playerID = e.playerID
JOIN career_info c
    ON s.playerID = c.playerID
WHERE s.start_team = e.end_team
  AND c.career_length > 10;
  
-- PART IV: PLAYER COMPARISON ANALYSIS
-- 1. View the players table
	SELECT	*
    FROM	players;
-- 2. Which players have the same birthday?
SELECT
    p.playerID AS player1,
    pl.playerID AS player2,
    p.birthYear,
    p.birthMonth,
    p.birthDay
FROM players p
JOIN players pl
    ON p.birthYear = pl.birthYear
    AND p.birthMonth = pl.birthMonth
    AND p.birthDay = pl.birthDay
    AND p.playerID < pl.playerID;
    
-- 3. Create a summary table that shows for each team, what percent of players bat right, left and both
WITH team_players AS
(
    SELECT DISTINCT
        s.teamID,
        p.playerID,
        p.bats
    FROM salaries s
    JOIN players p
        ON s.playerID = p.playerID
)
SELECT
    teamID,
    ROUND(100 * SUM(CASE WHEN bats = 'R' THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_bat_right,
    ROUND(100 * SUM(CASE WHEN bats = 'L' THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_bat_left,
    ROUND(100 * SUM(CASE WHEN bats = 'B' THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_bat_both
FROM team_players
GROUP BY teamID
ORDER BY teamID;
-- 4. How have average height and weight at debut game changed over the years, and what's the decade-over-decade difference?
WITH decade_stats AS
(
    SELECT
        FLOOR(year(debut) / 10) * 10 AS decade,
        AVG(height) AS avg_height,
        AVG(weight) AS avg_weight
    FROM players
    WHERE debut IS NOT NULL
    GROUP BY decade
)
SELECT
    decade,
    ROUND(avg_height, 2) AS avg_height,
    ROUND(avg_weight, 2) AS avg_weight,
    ROUND(
        avg_height - LAG(avg_height) OVER (ORDER BY decade),
        2
    ) AS height_change_from_prev_decade,
    ROUND(
        avg_weight - LAG(avg_weight) OVER (ORDER BY decade),
        2
    ) AS weight_change_from_prev_decade
FROM decade_stats
ORDER BY decade;