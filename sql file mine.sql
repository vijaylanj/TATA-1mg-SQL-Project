use tata1mg_db;
#Query 1:  For October 2026, find total orders, delivered orders, revenue and average order value (AOV).

select  count(order_id)as Total_orders, 
round(sum(order_value))as Revenue, 
round(avg(order_value)) as Avg_Order_Value, 
round(sum(order_value)/count(order_id)) as AOV 
from orders  
where order_status="Delivered" 
and order_datetime >='2026-10-01' and order_datetime<'2026-11-01' 

 # Query 2 :List the top 10 cities by number of orders, with each city’s % share of all orders.

SELECT
    c.city_name,
    COUNT(*) AS orders,
    round(COUNT(*) / sum(count(*)) over() *100,2)	    AS pct_share
FROM orders o
JOIN customers cu
    ON cu.customer_id = o.customer_id
JOIN cities c
    ON c.city_id = cu.city_id
GROUP BY c.city_name
ORDER BY orders DESC
LIMIT 10;


 #Query 2--Another method
 
 select ci.city_name,count(o.order_id) as Total_orders,
 round((count(o.order_id)/(select count(*) from orders))*100,2) as Percent_share 
 from
 orders o
 join customers cu on cu.customer_id=o.customer_id
 join cities ci on cu.city_id=ci.city_id
 group by ci.city_name
 order by Total_orders desc
 limit 10;
 
 #Query 3 :For each express city, find the % of express orders delivered after 60 minutes.

 with cte1 as (
 select ci.city_name,
timestampdiff(minute,o.order_datetime,o.delivered_datetime) as Minutes_taken 
from cities ci
join customers using(city_id)
join  orders o using(customer_id)
where o.delivery_type='Express'
and o.delivered_datetime is not null)

select city_name,count(*),round(sum(Minutes_taken>60)/count(minutes_taken)*100) as breach_percent from cte1
group by city_name
order by breach_percent desc

# Query 4 : Compare Fever & Cold sales in Sep–Oct 2026 with Sep–Oct 2025, by region, with YoY growth %.


with cte1 as(
select 
ci.region,
sum(case when year(o.order_datetime)=2025
then oi.quantity*oi.unit_price 
else 0 end ) as sales_2025,
sum(case when year(o.order_datetime)=2026
then oi.quantity*oi.unit_price 
else 0 end ) sales_2026
from cities ci 
join customers using(city_id)
join orders o using(customer_id)
join order_items oi using(order_id)
join products p using(product_id)
where p.category='Fever & Cold'
and year(o.order_datetime)in (2025,2026)
and month(o.order_datetime) in (9,10)
and o.order_status='Delivered'
group by ci.region
)

select region,sales_2026,sales_2025,ROUND((sales_2026-sales_2025)/sales_2025 *100) as YOY_percent from cte1;

# another method for citywise details/(for region wise replace city_name with region)
with cte1 as(
select ci.city_name,oi.quantity*oi.unit_price as sales,
o.order_datetime
 from cities ci
 join customers cu using(city_id)
join orders o using(customer_id)
join order_items oi using(order_id)
join products p using(product_id)
where p.category="Fever & Cold"
and o.order_status="Delivered"
and oi.item_status="Fulfilled"
),
cte2026 as 
(select city_name,sum(sales) as Sales_2026 from cte1 where 
order_datetime>="2026-09-01" and order_datetime<="2026-10-30"
group by city_name),

cte2025 as 
(select city_name,sum(sales) as Sales_2025 from cte1 where 
order_datetime>="2025-09-01" and order_datetime<="2025-10-30"
group by city_name)
select cte2026.city_name,cte2025.Sales_2025,cte2026.Sales_2026,
round((cte2026.Sales_2026-cte2025.Sales_2025)/cte2025.Sales_2025 *100) as YOY_percent
 from
cte2026 join cte2025 using(city_name)
order by YOY_percent desc;

# Query 5 :Count fever-panel test bookings per city per week since Aug 2026. Flag weeks that jumped more than 50% over the previous week.


with cte1 as
(select ci.city_name,week(lb.booking_datetime) as week from cities ci
join customers using(city_id)
join lab_bookings lb using(customer_id)
join lab_tests lt using(test_id)
where lt.test_name="Dengue NS1 Antigen"
and lb.booking_datetime >="2026-08-01"
)
select city_name,week,count(week) from cte1
group by city_name,week 
order by city_name,week asc


# another method
WITH weekly AS (
    SELECT
        c.city_name,
        YEARWEEK(b.booking_datetime, 3) AS yr_wk,
        COUNT(*) AS bookings
    FROM lab_bookings b
    JOIN lab_tests t
        ON t.test_id = b.test_id
    JOIN phlebotomists ph
        ON ph.phlebotomist_id = b.phlebotomist_id
    JOIN cities c
        ON c.city_id = ph.city_id
    WHERE t.test_category = 'Fever Panel'
      AND b.booking_datetime >= '2026-08-01'
    GROUP BY c.city_name, yr_wk
),

wow AS (
    SELECT
        *,
        LAG(bookings) OVER (
            PARTITION BY city_name
            ORDER BY yr_wk
        ) AS prev_week
    FROM weekly
)

SELECT
    city_name,
    yr_wk,
    prev_week,
    bookings,
    ROUND(
        100.0 * (bookings - prev_week)
        / NULLIF(prev_week, 0), 1
    ) AS wow_growth_pct
FROM wow
WHERE bookings >= 15
  AND prev_week > 0
  AND (bookings - prev_week) / prev_week > 0.5
ORDER BY yr_wk, city_name;


# Query 6 : For Sep–Oct 2026, list Fever & Cold products marked Out of Stock, with orders affected and units lost, by city.

with cte1 as(
select ci.city_name ,p.product_name from products p
join order_items oi using(product_id)
join orders o using(order_id)
join customers cu using(customer_id)
join cities ci using(city_id)
where p.category="Fever & Cold"
and oi.item_status="Out of Stock"
and o.order_datetime >"2026-09-01" and o.order_datetime<"2026-11-01"
)
select city_name,product_name,count(product_name) as Lost_orders from cte1
group by city_name,product_name having count(*) >5
order by Lost_orders desc

# Query 7 : Rank phlebotomists within each city by completed collections. Return ranks 1 to 3, including ties.

select * from lab_bookings
select * from phlebotomists
select * from cities
# ranking is based on the maximum number of tests collected citywise. First three rankings are done for each cities.
with Citiwise as (
select ci.city_name,p.phlebotomist_name,
sum(lb.collection_status="Collected") as Collected,
sum(lb.collection_status="Missed") as Missed
from cities ci
join phlebotomists p using(city_id)
join lab_bookings lb using(phlebotomist_id)
group by ci.city_name,p.phlebotomist_name
),
rankg as (
select *,dense_rank() over(
partition by city_name order by Collected desc)
as rank_pos from Citiwise
)

select city_name,phlebotomist_name,rank_pos,Collected,Missed
from rankg 
where rank_pos<=3
order by city_name,rank_pos;

# Query 8 : By category, find items switched to a cheaper generic, the % switched, and total customer savings.


SELECT bought.category,
COUNT(*) AS total_items,
SUM(oi.substituted_from_product_id ) AS switched_items,
ROUND(100*SUM(oi.substituted_from_product_id )/COUNT(*),2) AS switched_pct,
ROUND(SUM((original.selling_price-oi.unit_price)*oi.quantity),2) AS customer_savings
FROM order_items oi
JOIN products bought ON bought.product_id=oi.product_id
LEFT JOIN products original ON original.product_id=oi.substituted_from_product_id
WHERE oi.item_status='Fulfilled'
GROUP BY bought.category
ORDER BY customer_savings DESC;

#to understand Left Join concept, use the following query. It will give all rows in CUSTOMERS table which are not present in ORDERS table meaning Those
#customers which have not placed any orders.
SELECT c.*,o.*
FROM customers c 
LEFT JOIN orders o
ON c.customer_id=o.customer_id
WHERE o.customer_id IS NULL;



with CTE1 as(
SELECT p.category,oi.product_id,
p.product_name AS substituted_product,
oi.substituted_from_product_id  ,
pro.product_name AS original_product
FROM order_items oi
LEFT JOIN products p
ON oi.product_id=p.product_id
LEFT JOIN products pro
ON oi.substituted_from_product_id=pro.product_id
WHERE oi.substituted_from_product_id IS NOT NULL
)
select category,count(substituted_from_product_id) as Original_Products  from CTE1 
group by category;




# Query 9:Pune’s express problem: which hour of the day has the highest average delivery time?

select hour(o.delivered_datetime) as Hour_wise,count(*) as Number_of_orders,
avg(TIMESTAMPDIFF(HOUR, o.order_datetime, o.delivered_datetime)) AS avg_del_time
 from orders o 
join customers cu using (customer_id)
join cities ci using( city_id)
where o.delivery_type="Express" and ci.city_name="Pune" 
group by Hour_wise 
order by avg_del_time desc

# Query 10:  Which acquisition channel brings customers with the highest average order value

select * from consultations;
select * from orders;

select consult_mode,(avg(order_value)) from consultations cons
join customers using (customer_id)
join orders using (customer_id)
group by consult_mode

# chat channel brings highest avg order value with Rs.1169

# Query11:  Which lab tests have the highest share of Missed or Rescheduled collections?
select * from lab_bookings
select * from lab_tests

select test_name,count(*) as Test_Orders from lab_tests
join lab_bookings using( test_id)
where collection_status in ("Missed","Rescheduled" )
group by test_name
order by Test_Orders desc
limit 3

#solution : CBC test has the Highest Share with 158 Missed/resheduled tests

# Query 12: Which customers bought Diabetes medicines 3+ times but ordered nothing in October 2026?

select customer_name,count(*) as Numbers from customers
join orders o using (customer_id)
join order_items oi using (order_id)
join products p using(product_id)
where p.category="Diabetes"
and oi.item_status="Fulfilled"
and o.order_status="Delivered"
and year(o.order_datetime)="2026"
and month(o.order_datetime)!=10
group by customer_name having count(*)>=3
order by Numbers desc

# Query13:  Are COD orders cancelled more often than UPI or card orders?


select payment_mode,count(*) from orders
where order_status in ("Cancelled")
group by payment_mode
order by count(*) desc

#Ans : No,COD orders are not cancelled more. UPI are cancelled more.

