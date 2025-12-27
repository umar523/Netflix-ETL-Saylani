-- First, drop existing tables if they exist
IF OBJECT_ID('netflix', 'U') IS NOT NULL
    DROP TABLE netflix;

IF OBJECT_ID('netflix_genre', 'U') IS NOT NULL
    DROP TABLE netflix_genre;

IF OBJECT_ID('netflix_directors', 'U') IS NOT NULL
    DROP TABLE netflix_directors;

IF OBJECT_ID('netflix_country', 'U') IS NOT NULL
    DROP TABLE netflix_country;

IF OBJECT_ID('netflix_cast', 'U') IS NOT NULL
    DROP TABLE netflix_cast;

-- Check for duplicates
select show_id,COUNT(*) 
from netflix_raw
group by show_id 
having COUNT(*)>1;

-- Find duplicate titles with same type
select * from netflix_raw
where concat(upper(title),type)  in (
select concat(upper(title),type) 
from netflix_raw
group by upper(title) ,type
having COUNT(*)>1
)
order by title;

-- Create main netflix table from cleaned data
with cte as (
select * 
,ROW_NUMBER() over(partition by title , type order by show_id) as rn
from netflix_raw
)
select show_id,type,title,cast(date_added as date) as date_added,release_year
,rating,case when duration is null then rating else duration end as duration,description
into netflix
from cte;

select * from netflix;

-- Create genre table
select show_id , trim(value) as genre
into netflix_genre
from netflix_raw
cross apply string_split(listed_in,',');

-- Check if director column contains comma-separated values
-- First, let's check the structure
SELECT TOP 5 director FROM netflix_raw;

-- Based on the check, create directors table appropriately
-- Option 1: If director is comma-separated
select show_id , trim(value) as director
into netflix_directors
from netflix_raw
cross apply string_split(director,',');

-- Option 2: If director is single value (use this instead if needed):
-- select show_id, trim(director) as director
-- into netflix_directors
-- from netflix_raw
-- where director is not null and director != '';

-- Create country table
-- Check structure first
SELECT TOP 5 country FROM netflix_raw;

-- Create country table (assuming comma-separated values)
select show_id , trim(value) as country
into netflix_country
from netflix_raw
cross apply string_split(country,',');

-- Now you can populate missing values in country (if any)
-- First check if there are null countries in netflix_raw
SELECT COUNT(*) as null_countries 
FROM netflix_raw 
WHERE country IS NULL OR country = '';

-- If you need to handle missing countries, you can use this approach:
-- First, ensure all shows have at least one country entry
INSERT INTO netflix_country (show_id, country)
SELECT nr.show_id, 'Unknown'
FROM netflix_raw nr
WHERE nr.show_id NOT IN (SELECT show_id FROM netflix_country)
AND (nr.country IS NULL OR nr.country = '');

select * from netflix_raw where director='Ahishor Solomon';

select director,country
from  netflix_country nc
inner join netflix_directors nd on nc.show_id=nd.show_id
group by director,country;

-- Check for null durations
select * from netflix_raw where duration is null;

-- Now run your analysis queries

--netflix data analysis

/*1  for each director count the no of movies and tv shows created by them in separate columns 
for directors who have created tv shows and movies both */
select nd.director 
,COUNT(distinct case when n.type='Movie' then n.show_id end) as no_of_movies
,COUNT(distinct case when n.type='TV Show' then n.show_id end) as no_of_tvshow
from netflix n
inner join netflix_directors nd on n.show_id=nd.show_id
group by nd.director
having COUNT(distinct n.type)>1;


--2 which country has highest number of comedy movies 
select  top 1 nc.country , COUNT(distinct ng.show_id ) as no_of_movies
from netflix_genre ng
inner join netflix_country nc on ng.show_id=nc.show_id
inner join netflix n on ng.show_id=nc.show_id
where ng.genre='Comedies' and n.type='Movie'
group by  nc.country
order by no_of_movies desc;


--3 for each year (as per date added to netflix), which director has maximum number of movies released
with cte as (
select nd.director,YEAR(date_added) as date_year,count(n.show_id) as no_of_movies
from netflix n
inner join netflix_directors nd on n.show_id=nd.show_id
where type='Movie'
group by nd.director,YEAR(date_added)
)
, cte2 as (
select *
, ROW_NUMBER() over(partition by date_year order by no_of_movies desc, director) as rn
from cte
--order by date_year, no_of_movies desc
)
select * from cte2 where rn=1;


--4 what is average duration of movies in each genre
select ng.genre , avg(cast(REPLACE(duration,' min','') AS int)) as avg_duration
from netflix n
inner join netflix_genre ng on n.show_id=ng.show_id
where type='Movie'
group by ng.genre;


--5  find the list of directors who have created horror and comedy movies both.
-- display director names along with number of comedy and horror movies directed by them 
select nd.director
, count(distinct case when ng.genre='Comedies' then n.show_id end) as no_of_comedy 
, count(distinct case when ng.genre='Horror Movies' then n.show_id end) as no_of_horror
from netflix n
inner join netflix_genre ng on n.show_id=ng.show_id
inner join netflix_directors nd on n.show_id=nd.show_id
where type='Movie' and ng.genre in ('Comedies','Horror Movies')
group by nd.director
having COUNT(distinct ng.genre)=2;

select * from netflix_genre where show_id in 
(select show_id from netflix_directors where director='Steve Brill')
order by genre;