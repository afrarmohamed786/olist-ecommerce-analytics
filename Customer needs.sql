/* ============================================================================
PROJECT:      Olist E-Commerce End-to-End Business & Customer Analytics
AUTHOR:       [Mohamed Nimnaz Mohamed Afrar]
SQL DIALECT:  MySQL 8.0+
DATASET:      Brazilian E-Commerce Public Dataset by Olist (~100k Orders)

===============================================================================
MASTER EXECUTIVE SUMMARY (ALL 9 CHALLENGES)
===============================================================================
1. Top Products Leaderboard by Category (Partitioned Dense Ranking):
   - Deduplicated product SKUs and applied `DENSE_RANK() OVER (PARTITION BY category)` 
     to isolate the Top 3 highest-priced distinct items per vertical without 
     rank gaps, surfacing flagship SKUs up to $2,990 (Agro Industry & Commerce) 
     and $1,599 (Air Conditioning).

2. Platform-Wide Customer Retention Baseline:
   - Rolled up order history across 96,095 unique customers: only 2,997 (3.12%) 
     ever placed more than one order, proving Olist operates predominantly as 
     a single-transaction acquisition marketplace rather than a retention engine.

3. Customer Reorder Velocity & Time-to-Second-Purchase:
   - Measured inter-order intervals via `LAG()` and `DATEDIFF()`: the largest 
     cohort of repeat buyers reorders within 30 days, followed by 619 customers 
     within 90 days and 1,020 taking over 3 months—defining the exact 30-day 
     window for automated win-back campaigns.

4. Monthly Revenue Trends & Seasonality (MoM Growth):
   - Tracked 2017–2018 monthly GMV trajectories: November 2017 peaked above $1M 
     (+52% MoM Black Friday surge), while June and post-holiday December showed 
     consistent seasonal contractions.

5. Repeat Purchase Frequency Distribution:
   - Segmented customer order counts to expose severe drop-off: >95% of buyers 
     purchase once, ~2% purchase twice, and just 0.26% reach true multi-order 
     loyalty.

6. Pareto Analysis (80/20 Rule on Category Revenue):
   - Used cumulative running totals (`SUM() OVER ()`) to prove that just 17 of 
     72 categories (23% of the catalog)—led by Health & Beauty, Watches, and 
     Bed & Bath—generate 80% of total platform revenue.

7. Market Basket Analysis (Product Cross-Selling):
   - Built a Self-Join on `order_items` to uncover top frequently bought-together 
     product pairs, providing direct data for bundle promotions and checkout upsells.

8. Customer Lifetime Value & RFM Segmentation:
   - Scored 95,419 unique customers via `DATEDIFF`, `NTILE(5)`, and `CASE WHEN`: 
     only 1.54% (1,472) are repeat VIP Whales (~$411 avg spend), while 18.46% 
     (17,611) are Big-Ticket One-Timers (~$404 avg spend)—our #1 retention target.

9. Logistics & Delivery SLA Impact on Reviews:
   - Proved that while ~92% of orders arrive on time (4.29 avg rating), the ~8% 
     late deliveries drop to a 2.57 rating with a >45% 1-star review rate—driving 
     nearly 40% of all 1-star complaints platform-wide.
============================================================================ */


/* ===================================================================================================
Challenge 1: The Top Products Leaderboard
 The Olist management team wants to know the Top 3 most expensive products in every product category.
 If there are ties in price, make sure they share the same rank, 
 but do not skip subsequent rank numbers.
 ======================================================================================================*/


WITH product_max_prices AS (
    SELECT 
        TRIM(REPLACE(t.product_category_name_english, '\r', '')) AS category,
        p.product_id,
        MAX(i.price) AS max_price
    FROM olist_order_items_dataset i
    JOIN olist_products_dataset p
        ON i.product_id = p.product_id
    JOIN product_category_name_translation t
        ON p.product_category_name = t.product_category_name
    GROUP BY category, p.product_id
),
most_expensive_products AS (
    SELECT 
        category,
        product_id,
        max_price,
        DENSE_RANK() OVER (PARTITION BY category ORDER BY max_price DESC) AS price_rank
    FROM product_max_prices
)
SELECT 
    category,
    product_id,
    max_price,
    price_rank
FROM most_expensive_products
WHERE price_rank <= 3
ORDER BY category ASC, price_rank ASC;

/* INSIGHT & RECOMMENDATION:
- Premium Pricing Ceiling: Flagship SKUs reach $2,990 in Agro Industry & Commerce 
  and $1,599 in Air Conditioning, establishing clear upper price anchors per vertical.
- Action: Feature these top-tier SKUs in high-intent search placements and pair them 
  with 10-to-12-month installment promotions (Challenge 5) to reduce checkout friction.
*/





/* ========================================================================================
 Challenge 2: Repeat Customer Rate
 The Olist executive team wants to know what percentage of their unique buyers 
 return to place more than one order. 
 ==========================================================================================*/

with unique_customers as(
select 	
		c.customer_unique_id,
        count(o.order_id) as order_count
from olist_customers_dataset c
join olist_orders_dataset o
	on c.customer_id = o.customer_id
group by c.customer_unique_id
		
)
select count(customer_unique_id) as total_unique_customers,
		sum(case when order_count > 1 then 1 else 0 end) as repeat_customers,
        round(sum(case when order_count > 1 then 1 else 0 end) / count(customer_unique_id) * 100, 2) as repeat_rate_pct
from unique_customers
;

/* INSIGHT & RECOMMENDATION (CHALLENGE 2):
- Baseline Health: Out of 96,095 unique customers on the platform, only 2,997 
  (3.12%) have ever placed more than one order. 
- Business Implication: Olist operates essentially as a single-transaction acquisition 
  marketplace rather than a high-frequency retention engine. 
- Action Plan: Because repeat purchase intent sits near 3%, growth depends entirely on 
  optimizing top-of-funnel acquisition while immediately engaging the ~18% high-ticket 
  one-timers (from Challenge 8) before they churn permanently.
*/


/* ==========================================================================================================
Challenge 3: Days Between Repeat Purchases
For customers who have placed more than one order, the marketing team wants to 
know how many days pass between each consecutive order so they can time their follow-up email campaigns.
=============================================================================================================*/

-- See the distribution of days between orders


WITH order_intervals AS (
    SELECT 
        DATEDIFF(
            o.order_purchase_timestamp, 
            LAG(o.order_purchase_timestamp, 1) OVER (
                PARTITION BY c.customer_unique_id 
                ORDER BY o.order_purchase_timestamp
            )
        ) AS days_between_orders
    FROM olist_customers_dataset c
    JOIN olist_orders_dataset o 
        ON c.customer_id = o.customer_id
)
SELECT 
    CASE 
        WHEN days_between_orders <= 30 THEN 'Within 1 Month'
        WHEN days_between_orders <= 90 THEN '1 to 3 Months'
        ELSE '3+ Months (Lapsed)'
    END AS reorder_window,
    COUNT(*) AS order_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_reorders
FROM order_intervals
WHERE days_between_orders IS NOT NULL
GROUP BY reorder_window
ORDER BY MIN(days_between_orders) ASC;

/* INSIGHT & RECOMMENDATION:
- Fast Conversion Window: The largest cohort of repeat buyers reorders within 
  30 days, followed by 619 orders in 1 to 3 months and 1,020 taking 3+ months.
- Action: Trigger automated post-purchase cross-sell emails within days 7–21 to 
  capture peak reorder intent before buyers lapse past the 30-day mark.
*/




/* ====================================================================================================================
 Challenge 4 
 Stakeholders don't just want to see total revenue by month; they want the percentage growth rate so they can show 
 investors or plan next month's budget.

 "Hey! Our executive team is putting together the investor update deck for next week. We need a clean breakdown of our 
 monthly revenue performance. Can you pull a report showing our total revenue month-by-month, along with the exact 
 Month-over-Month percentage growth rate? Specifically, flag for us if there are any months where growth dropped 
 negative so we can prepare talking points for the board." 
 ====================================================================================================================*/

with total_revenue_m_by_m as (
		select
			date_format(o.order_purchase_timestamp, '%Y-%m') as monthly_orders,
			sum(oi.price) as total_revenue
		from olist_orders_dataset o
		join olist_order_items_dataset oi
			on o.order_id = oi.order_id
		group by monthly_orders
)
select 	
		monthly_orders, 
        round(total_revenue, 2) as total_revenue,
        round(lag(total_revenue, 1) over (order by monthly_orders), 2) as previous_month_revenue,
        
        
        round(
        (total_revenue - lag(total_revenue, 1) over (order by monthly_orders))
        / lag(total_revenue, 1) over (order by monthly_orders) * 100, 2
        )
        as mom_growth_percentage
        
from total_revenue_m_by_m
WHERE monthly_orders BETWEEN '2017-01' AND '2018-08'
;

/*
I’ve finished pulling the Month-over-Month revenue and growth rate analysis. Here are the 3 key takeaways from the data:

 1. Peak Performance: November 2017 was our strongest month, crossing $1M in revenue (+52% MoM growth).
 2. Seasonality: We experience consistent dips every mid-year (June) and post-holiday (December).
 3. Data Health: The early months (late 2016) and September 2018 have incomplete transaction volume, 
    so I've isolated our core analysis to the 2017–2018 window for accuracy.*/



/*====================================================================================================================
 Challenge 5: Customer Retention & Repeat Purchase Rate!
 "Hey! Our retention team is planning a loyalty program. We need to know what percentage of our customer base has only
 ever bought from us once, versus how many customers are true repeat buyers. Can you pull a breakdown of customer order 
 frequencies?" 
 ====================================================================================================================*/


with customer_order_count as(
		-- Step 1: Find out how many total orders each unique customer placed
		select
			customer_unique_id,
			count(distinct o.order_id) as total_orders
        from olist_customers_dataset c
        join olist_orders_dataset o
			on c.customer_id = o.customer_id
        group by customer_unique_id
		),
        -- 2nd CTE
        customer_segment as(
		-- Step 2: Bucket customers based on their order count
		select 
			case
				when total_orders = 1 then '1. One Time Buyer'
                when total_orders = 2 then '2. Repeat Buyer(2 times)'
                else '3. Loyal VIP (3+ Orders)'
			end as customer_segment,
            
            count(customer_unique_id) as number_of_customers
            
		from customer_order_count
		group by customer_segment
        order by customer_segment
        )
        
        -- Step 3: Calculate percentage share using a window function
		select 
			customer_segment,
			number_of_customers,
			round(
				number_of_customers * 100.0 / sum(number_of_customers) over(), 2
			) as percentage_of_total
        from customer_segment
        order by customer_segment;
	
/*
   insight
   More than 95% customers are 1 time buyers and about 2% of customers repeated 2 times,
   but only 0.26% customers are loyal     */ 
        

/*====================================================================================================================
 challenge 6
 "Hey! Our merchandising team is arguing about our product catalog.  Some people want to list everything under the sun, 
 while others say we should focus only on what sells. Can you pull a breakdown of our product categories showing their 
 total revenue and their cumulative percentage share?  I need to know which categories are actually driving our business 
 so we can fix our inventory." 
 ====================================================================================================================*/

with cumulative_percentage as(
	select 	p.product_category_name,
			t.product_category_name_english,
			sum(price) as total_revenue
	from olist_products_dataset p
	left join product_category_name_translation t
			on p.product_category_name = t.product_category_name
	join olist_order_items_dataset i
			on p.product_id = i.product_id
	group by p.product_category_name,
			 t.product_category_name_english
)
	select
		COALESCE(product_category_name_english, product_category_name, 'Uncategorized') as product_category,
        round(total_revenue, 2) as total_revenue,
		round(total_revenue * 100.0 / sum(total_revenue) over (), 2) as total_share_pct,                                                                                   
        round(sum(total_revenue) over (order by total_revenue desc) * 100.0 / sum(total_revenue) over (), 2 ) as cumulative_percentage
    from cumulative_percentage
    ;
/*    
 Insight 
 
 "Just 17 out of 72 categories (23% of our catalog) generate 80% of total revenue—led by Health & Beauty, Watches, and
 Bed & Bath—while the remaining 55 categories make up the final 20%.Action Plan: Stop spreading ad spend and warehouse
 space evenly across all 72 categories. Reallocate 80% of our paid marketing budget to defend and scale our top 17 core 
 winners, and audit the bottom 30 categories (which generate under 0.2% each) to clear dead stock."

 Top 3 winners are Health & Beauty, Watches, Bed & Bath */


/* ====================================================================================================================
 Challenge 7
 Hey! We want to add a 'Frequently Bought Together' recommendation widget on our checkout  page to increase our Average 
 Order Value. Can you check our historical orders and find which two product categories are most frequently bought 
 together in the exact same order?" 
 ====================================================================================================================*/


WITH order_categories AS (
    SELECT 	
        oi.order_id AS order_id,
        COALESCE(t.product_category_name_english, p.product_category_name, 'Uncategorized') AS category
    FROM olist_products_dataset p
    LEFT JOIN product_category_name_translation t
        ON p.product_category_name = t.product_category_name
    JOIN olist_order_items_dataset oi
        ON p.product_id = oi.product_id
)
SELECT  
    a.category AS category_1,
    b.category AS category_2,
    COUNT(DISTINCT a.order_id) AS times_bought_together
FROM order_categories a
JOIN order_categories b
    ON a.order_id = b.order_id
WHERE a.category < b.category  -- Prevents self-pairs and duplicates (A+B vs B+A)
GROUP BY a.category, b.category
ORDER BY times_bought_together DESC
LIMIT 10;


/*
"Our Market Basket Analysis reveals that customers frequently co-purchase Bed Bath &  Table with Furniture Decor and 
Home Comfort. Because these categories drive our highest product affinity, we shouldn't just rely on organic browsing. 
We should immediately build a 'Complete Your Room' product bundle on checkout with a 5% bundle discount to drive Average
Order Value (AOV)." */


/*====================================================================================================================
 Challenge 8: RFM Customer Segmentation
"Hey! Our retention team wants to launch a VIP loyalty program for our best buyers  and a win-back campaign for lapsed 
customers. Can you pull a customer-level RFM (Recency, Frequency, Monetary) report?

We need to know for each customer:
		Recency: How many days has it been since their last purchase?
		Frequency: How many total orders have they placed?
		Monetary: What is their total lifetime spend?* 
====================================================================================================================*/
        

/* with customer_rfm as(
	select 	c.customer_unique_id as unique_customers,
			-- 1. Recency: Days since their last purchase (Olist data ends around Sept 2018)
			datediff('2018-09-03', max(o.order_purchase_timestamp)) as recency_days,
            -- 2. Frequency: Total unique orders placed
			count(distinct o.order_id) as frequency,
            -- 3. Monetary: Total lifetime spend
            sum(oi.price) as monetary_value
	from olist_customers_dataset c
	join olist_orders_dataset o
		on c.customer_id = o.customer_id
	join olist_order_items_dataset oi
		on o.order_id = oi.order_id
	group by c.customer_unique_id
	)
    select 	unique_customers,
			recency_days,
            frequency,
            round(monetary_value, 2) as monetary_value
    from customer_rfm
    order by monetary_value desc
    limit 10 */


/* 
#almost zero repeat purchases: 9 out of the top 10 highest-spending customers on the entire platform  only ever bought 1 time!
#Massive churn risk: The #1 spender ($13,440) hasn't been back in 339 days (nearly a year), and the #2 spender ($7,388)
 hasn't bought in 520 days.
#Hidden warm leads: Only three of those top 10 whales (763c8b1c..., 459bef48..., and 5d0a2980...) bought within the last
 55 days. */
;
    
-- challenge 8 part 2 - 2nd cte
with customer_rfm as(
	select 	c.customer_unique_id as unique_customers,
			-- 1. Recency: Days since their last purchase (Olist data ends around Sept 2018)
			datediff('2018-09-03', max(o.order_purchase_timestamp)) as recency_days,
            -- 2. Frequency: Total unique orders placed
			count(distinct o.order_id) as frequency,
            -- 3. Monetary: Total lifetime spend
            sum(oi.price) as monetary_value
	from olist_customers_dataset c
	join olist_orders_dataset o
		on c.customer_id = o.customer_id
	join olist_order_items_dataset oi
		on o.order_id = oi.order_id
	group by c.customer_unique_id
	),
    rfm_scores as(
		select
			*,
            NTILE(5) over (order by recency_days desc) as r_score, -- 5 = most recent
            NTILE(5) over (order by monetary_value ASC) as m_score -- 5 = highest_spend
		from customer_rfm
        )
    select
		case 
			when frequency > 1 and m_score = 5 then 'VIP Whales'
            when frequency = 1 and m_score = 5 then 'Big-Ticket One-Timers'
            when r_score = 1 then 'At-Risk / Churned'
            else 'Standard Buyers'
        end as customer_segment,
        count(*) as total_customers,
        round(avg(monetary_value), 2) as avg_spend,
        round(count(*) * 100.0 / sum(count(*)) over (), 2) as percentage_share
    from rfm_scores
    group by customer_segment
    order by avg_spend desc
   ;
 
 /*
While 64% of our customer base sits in the Standard tier, our biggest revenue opportunity is the 18.5%  (17,611 customers) 
sitting in Big-Ticket One-Timers. They match our VIP Whales in order value (~$404 vs. $411), yet we only retain 1.54% as
repeat VIPs. Rather than wasting ad budget trying to revive low-spend churned accounts ($74.73 avg spend), marketing 
should focus retention spend on converting that 18.5% high-ticket cohort into second-time buyers." */
    


/*====================================================================================================================
Challenge 9: Logistics & Delivery SLA Impact on Reviews
"Our customer support team is getting flooded with 1-star reviews, and we suspect shipping delays are the main culprit.
 Can you pull an analysis comparing On-Time Deliveries vs. Late Deliveries? We need to see:

	 1.Total order volume and percentage share for On-Time vs. Late orders.
	 2.How much a late delivery drops our Average Review Score (1 to 5 stars).
	 3.What percentage of late orders result in a 1-star review compared to on-time orders."* 
====================================================================================================================*/

with review as(
	select 	o.order_id,
			r.review_score,
            case
				when order_delivered_customer_date <= order_estimated_delivery_date then 'On-Time'
                else 'Late'
			end as delivery_status
	from olist_orders_dataset o
	join olist_order_reviews_dataset r
		on o.order_id = r.order_id
	where o.order_status = 'delivered' AND 
    o.order_delivered_customer_date is not null
    )
    select 	delivery_status,
			count(*) as total_orders,
            round(count(*) * 100.0 / sum(count(*)) over (), 2) as order_share_pct,
            round(avg(review_score), 2) as avg_rating,
            round(sum(case when review_score = 1 then 1 else 0 end) * 100.0 / count(*), 2) as 1_star_review
    from review
    group by delivery_status
    order by total_orders desc
;


/* Insight
"While Olist hits its delivery SLA on ~92% of orders (maintaining a healthy 4.29 average rating), the ~8% of orders that
arrive late suffer a catastrophic 1.72-star drop (down to 2.57),with over 45% resulting in a 1-star review (a 7x spike 
in 1-star rate compared to on-time shipments). Fixing logistics delays for that bottom 8% is the single highest-leverage
move to cut platform-wide 1-star complaints nearly in half."
*/








