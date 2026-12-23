select od.order_id,
		od.order_status,
        od.order_estimated_delivery_date,
        od.order_delivered_customer_date,
        r.review_id,
        r.review_score,
        r.review_comment_message
from olist_orders_dataset od
join olist_order_reviews_dataset r
	on od.order_id = r.order_id
order by od.order_id
limit 50;

-- Client Request: Task 1 — Review Sentiment vs. Delivery Speed
-- "Hi there! I'm trying to figure out if our delivery times are killing our customer satisfaction. 
-- Could you pull together a breakdown that shows whether late deliveries 
-- actually lead to lower review scores? Specifically, I want to know the average review score for orders that arrived on time versus orders that were late."

select avg(r.review_score) as avg_review_score,
	case 
    when order_delivered_customer_date > order_estimated_delivery_date then
    'Late'
    when order_delivered_customer_date <= order_estimated_delivery_date then
    'On Time'
    End as Late_or_ontime
from olist_orders_dataset od
join olist_order_reviews_dataset r
	on od.order_id = r.order_id
group by Late_or_ontime;

-------------------------------------------------------------------------------------------------------------------------

-- Client Request: Task 2 — Top Revenue-Generating Product Categories
-- "Great job on the delivery analysis—that's an eye-opening number. 
-- Next, I want to see where our actual money is coming from. 
-- Can you give me a list of our top 10 product categories by total sales revenue? 
-- Please make sure the category names are in English so my executive team can read them easily, 
-- and include both the total revenue and the total number of items sold for each category."


select  t.product_category_name_english as English_Category_Name,
        ROUND(sum(oi.price), 2) as sumtotal_revenue,
        count(oi.order_item_id) as total_item_count
from olist_order_items_dataset oi
join olist_products_dataset p
	on oi.product_id = p.product_id
join product_category_name_translation t
	on p.product_category_name = t.product_category_name
group by t.product_category_name_english 
order by sumtotal_revenue desc
LIMIT 10; 

-- Report


------------------------------------------------------------------------------------------------------------------------

-- Client Request: Task 3 — Regional Market & Shipping Cost Analysis
-- "Those category numbers give us great clarity on what sells best. 
-- Now I want to look at geography and logistics. 
-- Can you give me a breakdown of our top 10 Brazilian states by total order volume? 
-- For each of those top 10 states, 
-- I also want to see the average shipping cost (freight value) 
-- so we can spot which regions are costing our customers the most to ship to."

select 	c.customer_state,
		count(DISTINCT o.order_id) AS Total_Order_Volume,
		ROUND(avg(oi.freight_value), 2) AS avg_freight_value
from olist_customers_dataset c
join olist_orders_dataset o
	on o.customer_id = c.customer_id
join olist_order_items_dataset oi
	on o.order_id = oi.order_id
group by c.customer_state
order by Total_Order_Volume desc
limit 10;

-- Insight
-- "Olist's demand is heavily concentrated in São Paulo (41k+ orders), 
-- where shipping averages R$ 15.15. However, expanding into high-potential markets like Bahia 
-- (R$ 26.36 avg. freight) is hindered by steep logistics costs—setting up 
-- regional fulfillment hubs or negotiating carrier discounts for the Northeast could unlock major growth."
        
-------------------------------------------------------------------------------------------------------------------------

-- Task 4 — Payment Methods & Installment Behavior
-- "Now that we understand where our customers live and what they buy, 
-- I want to understand how they pay. Can you give me a breakdown of all payment types used on our platform? 
-- For each payment type, I want to see the total number of transactions, 
-- the total payment value, and the average number of installments customers choose."


select 	payment_type,
		count(order_id) as Total_no_of_transactions,
        sum(payment_value) as total_payment_value,
        ROUND(avg(payment_installments), 2) as average_number_of_installments
from olist_order_payments_dataset
group by payment_type
order by total_payment_value desc;


--  Insight
-- "Credit cards generate nearly 80% of Olist's revenue (R$ 12.54M), 
-- fueled by an average of 3.51 installments per purchase. 
-- Meanwhile, Boleto Bancário accounts for ~19% of transactions (R$ 2.87M). 
-- Promoting flexible installment plans on high-ticket categories (like Health & Beauty and Watches) 
-- while offering small instant-payment incentives can maximize both average order value and cash flow speed."


-------------------------------------------------------------------------------------------------------------------------

-- Task 5 — Customer Retention & Repeat Purchase Rate
-- "We've spent a lot of effort acquiring customers across Brazil, especially in São Paulo. 
-- For our final analysis, I need to know how good we are at keeping them. 
-- Can you calculate our total unique customers, how many of them are repeat buyers (placed more than 1 order), 
-- and what our overall repeat purchase rate (%) is?"

with repeated_customers as(
select  c.customer_unique_id,
		count(distinct o.order_id) as order_count
from olist_customers_dataset c
join olist_orders_dataset o
	on c.customer_id = o.customer_id
group by c.customer_unique_id
)
select count(customer_unique_id) as total_unique_customers,
		sum(case when order_count > 1 then 1 else 0 end) as repeat_customers,
        ROUND(sum(case when order_count > 1 then 1 else 0 end) / count(customer_unique_id) * 100, 2) as repeat_rate_pct
from repeated_customers;

-- Insight
-- "Only 3.12% (2,997 of 96,095) of Olist's unique customers place a second order—revealing 
-- a massive reliance on one-time customer acquisition. 
-- Launching post-purchase email/WhatsApp remarketing, loyalty vouchers on second orders, and fixing delivery 
-- delays in high-volume categories can turn even a 2–3% lift in repeat rate into millions in recurring revenue."
