/*============================== 0. DATABASE ========================*/
IF DB_ID(N'ecommerce_analysis') IS NULL
    CREATE DATABASE ecommerce_analysis;
GO
USE ecommerce_analysis;
GO

/*============================== 1. DATA QUALITY CHECKS =============*/

SELECT 'orders' AS table_name, COUNT(*) AS row_count FROM dbo.raw_orders
UNION ALL SELECT 'order_items', COUNT(*) FROM dbo.raw_order_items
UNION ALL SELECT 'customers', COUNT(*) FROM dbo.raw_customers
UNION ALL SELECT 'products', COUNT(*) FROM dbo.raw_products;

-- NULL / blank checks

SELECT
 SUM(CASE WHEN TRY_CONVERT(INT,order_id) IS NULL THEN 1 ELSE 0 END) AS invalid_order_id,
 SUM(CASE WHEN TRY_CONVERT(INT,customer_id) IS NULL THEN 1 ELSE 0 END) AS invalid_customer_id,
 SUM(CASE WHEN TRY_CONVERT(DATE,order_date,23) IS NULL THEN 1 ELSE 0 END) AS invalid_order_date,
 SUM(CASE WHEN NULLIF(LTRIM(RTRIM(status)),'') IS NULL THEN 1 ELSE 0 END) AS blank_status
FROM dbo.raw_orders;

SELECT
 SUM(CASE WHEN TRY_CONVERT(INT,order_item_id) IS NULL THEN 1 ELSE 0 END) AS invalid_order_item_id,
 SUM(CASE WHEN TRY_CONVERT(INT,order_id) IS NULL THEN 1 ELSE 0 END) AS invalid_order_id,
 SUM(CASE WHEN TRY_CONVERT(INT,product_id) IS NULL THEN 1 ELSE 0 END) AS invalid_product_id,
 SUM(CASE WHEN TRY_CONVERT(INT,quantity) IS NULL THEN 1 ELSE 0 END) AS invalid_quantity,
 SUM(CASE WHEN TRY_CONVERT(DECIMAL(12,2),unit_price) IS NULL THEN 1 ELSE 0 END) AS invalid_unit_price
FROM dbo.raw_order_items;

SELECT
 SUM(CASE WHEN TRY_CONVERT(INT,customer_id) IS NULL THEN 1 ELSE 0 END) AS invalid_customer_id,
 SUM(CASE WHEN NULLIF(LTRIM(RTRIM(email)),'') IS NULL THEN 1 ELSE 0 END) AS blank_email,
 SUM(CASE WHEN TRY_CONVERT(DATE,join_date,23) IS NULL THEN 1 ELSE 0 END) AS invalid_join_date
FROM dbo.raw_customers;

SELECT
 SUM(CASE WHEN TRY_CONVERT(INT,product_id) IS NULL THEN 1 ELSE 0 END) AS invalid_product_id,
 SUM(CASE WHEN NULLIF(LTRIM(RTRIM(product_name)),'') IS NULL THEN 1 ELSE 0 END) AS blank_product_name,
 SUM(CASE WHEN TRY_CONVERT(DECIMAL(12,2),unit_price) IS NULL THEN 1 ELSE 0 END) AS invalid_unit_price,
 SUM(CASE WHEN TRY_CONVERT(DECIMAL(12,2),cost_price) IS NULL THEN 1 ELSE 0 END) AS invalid_cost_price
FROM dbo.raw_products;

-- Duplicate key candidates

SELECT TRY_CONVERT(INT,order_id) AS order_id, COUNT(*) AS occurrences
FROM dbo.raw_orders GROUP BY TRY_CONVERT(INT,order_id)
HAVING COUNT(*) > 1;

SELECT TRY_CONVERT(INT,order_item_id) AS order_item_id, COUNT(*) AS occurrences
FROM dbo.raw_order_items GROUP BY TRY_CONVERT(INT,order_item_id)
HAVING COUNT(*) > 1;

SELECT TRY_CONVERT(INT,customer_id) AS customer_id, COUNT(*) AS occurrences
FROM dbo.raw_customers GROUP BY TRY_CONVERT(INT,customer_id)
HAVING COUNT(*) > 1;

SELECT TRY_CONVERT(INT,product_id) AS product_id, COUNT(*) AS occurrences
FROM dbo.raw_products GROUP BY TRY_CONVERT(INT,product_id)
HAVING COUNT(*) > 1;


-- Invalid values / ranges

SELECT * FROM dbo.raw_order_items
WHERE TRY_CONVERT(INT,quantity) <= 0
   OR TRY_CONVERT(DECIMAL(12,2),unit_price) < 0
   OR TRY_CONVERT(DECIMAL(5,2),discount_pct) NOT BETWEEN 0 AND 100;

SELECT * FROM dbo.raw_orders
WHERE TRY_CONVERT(DECIMAL(12,2),shipping_cost) < 0
   OR TRY_CONVERT(DECIMAL(5,2),discount_pct) NOT BETWEEN 0 AND 100;

SELECT * FROM dbo.raw_products
WHERE TRY_CONVERT(DECIMAL(12,2),unit_price) < 0
   OR TRY_CONVERT(DECIMAL(12,2),cost_price) < 0;

-- Orphan foreign keys

SELECT oi.* FROM dbo.raw_order_items oi
LEFT JOIN dbo.raw_orders o ON TRY_CONVERT(INT,oi.order_id)=TRY_CONVERT(INT,o.order_id)
WHERE o.order_id IS NULL;

SELECT oi.* FROM dbo.raw_order_items oi
LEFT JOIN dbo.raw_products p ON TRY_CONVERT(INT,oi.product_id)=TRY_CONVERT(INT,p.product_id)
WHERE p.product_id IS NULL;

SELECT o.* FROM dbo.raw_orders o
LEFT JOIN dbo.raw_customers c ON TRY_CONVERT(INT,o.customer_id)=TRY_CONVERT(INT,c.customer_id)
WHERE c.customer_id IS NULL;

/*============================== 2. CLEAN TABLES ====================
 Re-runnable: drops and rebuilds the clean tables. Date style 23 is
 yyyy-mm-dd
=====================================================================*/

IF OBJECT_ID('dbo.order_items','U') IS NOT NULL DROP TABLE dbo.order_items;
IF OBJECT_ID('dbo.orders','U') IS NOT NULL DROP TABLE dbo.orders;
IF OBJECT_ID('dbo.customers','U') IS NOT NULL DROP TABLE dbo.customers;
IF OBJECT_ID('dbo.products','U') IS NOT NULL DROP TABLE dbo.products;
GO

WITH dedup AS (
 SELECT *, ROW_NUMBER() OVER(PARTITION BY TRY_CONVERT(INT,order_id) ORDER BY (TRY_CONVERT(DATE,order_date,23)) DESC) AS rn
 FROM dbo.raw_orders
)
SELECT
 TRY_CONVERT(INT,order_id) AS order_id,
 TRY_CONVERT(INT,customer_id) AS customer_id,
 TRY_CONVERT(DATE,order_date,23) AS order_date,
 UPPER(LTRIM(RTRIM(status))) AS status,
 LTRIM(RTRIM(payment_method)) AS payment_method,
 TRY_CONVERT(DECIMAL(12,2),shipping_cost) AS shipping_cost,
 TRY_CONVERT(DECIMAL(5,2),discount_pct) AS discount_pct
INTO dbo.orders
FROM dedup
WHERE rn=1
  AND TRY_CONVERT(INT,order_id) IS NOT NULL
  AND TRY_CONVERT(INT,customer_id) IS NOT NULL
  AND TRY_CONVERT(DATE,order_date,23) IS NOT NULL
  AND NULLIF(LTRIM(RTRIM(status)),'') IS NOT NULL
  AND TRY_CONVERT(DECIMAL(12,2),shipping_cost)>=0
  AND TRY_CONVERT(DECIMAL(5,2),discount_pct) BETWEEN 0 AND 100;
GO

WITH dedup AS (
 SELECT *, ROW_NUMBER() OVER(PARTITION BY TRY_CONVERT(INT,order_item_id) ORDER BY (SELECT NULL)) AS rn
 FROM dbo.raw_order_items
)
SELECT
 TRY_CONVERT(INT,order_item_id) AS order_item_id,
 TRY_CONVERT(INT,order_id) AS order_id,
 TRY_CONVERT(INT,product_id) AS product_id,
 TRY_CONVERT(INT,quantity) AS quantity,
 TRY_CONVERT(DECIMAL(12,2),unit_price) AS unit_price,
 TRY_CONVERT(DECIMAL(5,2),discount_pct) AS discount_pct
INTO dbo.order_items
FROM dedup
WHERE rn=1
  AND TRY_CONVERT(INT,order_item_id) IS NOT NULL
  AND TRY_CONVERT(INT,order_id) IS NOT NULL
  AND TRY_CONVERT(INT,product_id) IS NOT NULL
  AND TRY_CONVERT(INT,quantity)>0
  AND TRY_CONVERT(DECIMAL(12,2),unit_price)>=0
  AND TRY_CONVERT(DECIMAL(5,2),discount_pct) BETWEEN 0 AND 100;
GO

WITH dedup AS (
 SELECT *, ROW_NUMBER() OVER(PARTITION BY TRY_CONVERT(INT,customer_id) ORDER BY (TRY_CONVERT(DATE,join_date,23)) DESC) AS rn
 FROM dbo.raw_customers
)
SELECT
 TRY_CONVERT(INT,customer_id) AS customer_id,
 LTRIM(RTRIM(first_name)) AS first_name,
 LTRIM(RTRIM(last_name)) AS last_name,
 LOWER(LTRIM(RTRIM(email))) AS email,
 LTRIM(RTRIM(city)) AS city,
 LTRIM(RTRIM(state)) AS state,
 LTRIM(RTRIM(region)) AS region,
 LTRIM(RTRIM(segment)) AS segment,
 TRY_CONVERT(DATE,join_date,23) AS join_date
INTO dbo.customers
FROM dedup
WHERE rn=1
  AND TRY_CONVERT(INT,customer_id) IS NOT NULL
  AND NULLIF(LTRIM(RTRIM(email)),'') IS NOT NULL
  AND TRY_CONVERT(DATE,join_date,23) IS NOT NULL;
GO

WITH dedup AS (
 SELECT *, ROW_NUMBER() OVER(PARTITION BY TRY_CONVERT(INT,product_id) ORDER BY (SELECT NULL)) AS rn
 FROM dbo.raw_products
)
SELECT
 TRY_CONVERT(INT,product_id) AS product_id,
 LTRIM(RTRIM(product_name)) AS product_name,
 LTRIM(RTRIM(category)) AS category,
 TRY_CONVERT(DECIMAL(12,2),unit_price) AS unit_price,
 TRY_CONVERT(DECIMAL(12,2),cost_price) AS cost_price
INTO dbo.products
FROM dedup
WHERE rn=1
  AND TRY_CONVERT(INT,product_id) IS NOT NULL
  AND NULLIF(LTRIM(RTRIM(product_name)),'') IS NOT NULL
  AND TRY_CONVERT(DECIMAL(12,2),unit_price)>=0
  AND TRY_CONVERT(DECIMAL(12,2),cost_price)>=0;
GO

ALTER TABLE dbo.orders
ALTER COLUMN order_id INT NOT NULL;
ALTER TABLE dbo.orders ADD CONSTRAINT PK_orders PRIMARY KEY(order_id);

ALTER TABLE dbo.order_items
ALTER COLUMN order_item_id INT NOT NULL;
ALTER TABLE dbo.order_items ADD CONSTRAINT PK_order_items PRIMARY KEY(order_item_id);

ALTER TABLE dbo.customers
ALTER COLUMN customer_id INT NOT NULL;
ALTER TABLE dbo.customers ADD CONSTRAINT PK_customers PRIMARY KEY(customer_id);

ALTER TABLE dbo.products
ALTER COLUMN product_id INT NOT NULL;
ALTER TABLE dbo.products ADD CONSTRAINT PK_products PRIMARY KEY(product_id);

CREATE INDEX IX_orders_customer ON dbo.orders(customer_id);
CREATE INDEX IX_orders_date ON dbo.orders(order_date);
CREATE INDEX IX_orders_status ON dbo.orders(status);
CREATE INDEX IX_items_order ON dbo.order_items(order_id);
CREATE INDEX IX_items_product ON dbo.order_items(product_id);
CREATE INDEX IX_customers_region ON dbo.customers(region);
CREATE INDEX IX_products_category ON dbo.products(category);
GO

SELECT 'orders' AS table_name,COUNT(*) AS row_count FROM dbo.orders
UNION ALL SELECT 'order_items',COUNT(*) FROM dbo.order_items
UNION ALL SELECT 'customers',COUNT(*) FROM dbo.customers
UNION ALL SELECT 'products',COUNT(*) FROM dbo.products;

SELECT MIN(order_date) AS first_order_date,MAX(order_date) AS last_order_date FROM dbo.orders;

SELECT DISTINCT status FROM dbo.orders;
SELECT DISTINCT payment_method FROM dbo.orders;
SELECT DISTINCT region FROM dbo.customers;
SELECT DISTINCT category FROM dbo.products;

/*============================== 3. COMMON SALES VIEW ================
 Item discount is applied first. Order-level discount is applied after
 item discount. Use the view for all delivered-sales analyses.
=====================================================================*/

CREATE OR ALTER VIEW dbo.vw_order_line_sales
AS
SELECT
 o.order_id,o.customer_id,o.order_date,o.status,o.payment_method,
 o.shipping_cost,o.discount_pct AS order_discount_pct,
 oi.order_item_id,oi.product_id,oi.quantity,
 p.product_name,p.category,oi.unit_price,p.cost_price,
 oi.discount_pct AS item_discount_pct,
 CAST(oi.quantity*oi.unit_price AS DECIMAL(18,2)) AS gross_line_revenue,
 CAST(oi.quantity*oi.unit_price*(1.0-oi.discount_pct/100.0) AS DECIMAL(18,2)) AS after_item_discount,
 CAST(oi.quantity*oi.unit_price*(1.0-oi.discount_pct/100.0)*(1.0-o.discount_pct/100.0) AS DECIMAL(18,2)) AS net_revenue,
 CAST(oi.quantity*p.cost_price AS DECIMAL(18,2)) AS total_cost,
 CAST(oi.quantity*oi.unit_price*(1.0-oi.discount_pct/100.0)*(1.0-o.discount_pct/100.0)-oi.quantity*p.cost_price AS DECIMAL(18,2)) AS profit
FROM dbo.orders o
JOIN dbo.order_items oi ON o.order_id=oi.order_id
JOIN dbo.products p ON oi.product_id=p.product_id;
GO

/*============================== Q1. TOTAL REVENUE, ORDERS, AOV ======*/

SELECT
 CAST(SUM(net_revenue) AS DECIMAL(18,2)) AS total_revenue,
 COUNT(DISTINCT order_id) AS total_orders,
 CAST(SUM(net_revenue)/NULLIF(COUNT(DISTINCT order_id),0) AS DECIMAL(18,2)) AS average_order_value
FROM dbo.vw_order_line_sales WHERE status='DELIVERED';

/*============================== Q2. MONTHLY REVENUE TREND ===========*/

SELECT
 DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1) AS order_month,
 CAST(SUM(net_revenue) AS DECIMAL(18,2)) AS monthly_revenue,
 COUNT(DISTINCT order_id) AS total_orders
FROM dbo.vw_order_line_sales
WHERE status='DELIVERED'
GROUP BY DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1)
ORDER BY order_month;

/*============================== Q3. MONTH-OVER-MONTH GROWTH =========*/

WITH monthly_revenue AS (
 SELECT DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1) AS month_start,
        SUM(net_revenue) AS revenue
 FROM dbo.vw_order_line_sales WHERE status='DELIVERED'
 GROUP BY DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1)
), revenue_with_previous AS (
 SELECT month_start,revenue,LAG(revenue) OVER(ORDER BY month_start) AS previous_month_revenue
 FROM monthly_revenue
)
SELECT month_start,CAST(revenue AS DECIMAL(18,2)) AS current_revenue,
 CAST(previous_month_revenue AS DECIMAL(18,2)) AS previous_month_revenue,
 CAST(100.0*(revenue-previous_month_revenue)/NULLIF(previous_month_revenue,0) AS DECIMAL(10,2)) AS mom_growth_pct
FROM revenue_with_previous ORDER BY month_start;

/*============================== Q4. TOP 10 PRODUCTS BY REVENUE ======*/

SELECT TOP (10) product_id,product_name,
 CAST(SUM(net_revenue) AS DECIMAL(18,2)) AS total_revenue,
 SUM(quantity) AS units_sold
FROM dbo.vw_order_line_sales WHERE status='DELIVERED'
GROUP BY product_id,product_name ORDER BY total_revenue DESC;

/*============================== Q5. CATEGORY PROFIT MARGIN =========*/

SELECT category,
 CAST(SUM(net_revenue) AS DECIMAL(18,2)) AS revenue,
 CAST(SUM(total_cost) AS DECIMAL(18,2)) AS total_cost,
 CAST(SUM(profit) AS DECIMAL(18,2)) AS total_profit,
 CONCAT(CAST(100.0*SUM(profit)/NULLIF(SUM(net_revenue),0) AS DECIMAL(10,2)),'%') AS profit_margin_pct
FROM dbo.vw_order_line_sales WHERE status='DELIVERED'
GROUP BY category ORDER BY profit_margin_pct DESC;

/*============================== Q6. PRODUCT RANK IN CATEGORY =======*/

WITH product_revenue AS (
 SELECT category,product_id,product_name,SUM(net_revenue) AS revenue
 FROM dbo.vw_order_line_sales WHERE status='DELIVERED'
 GROUP BY category,product_id,product_name
)
SELECT category,product_name,CAST(revenue AS DECIMAL(18,2)) AS revenue,
 RANK() OVER(PARTITION BY category ORDER BY revenue DESC) AS product_rank
FROM product_revenue ORDER BY category,product_rank;

/*============================== Q7. CUSTOMER LIFETIME VALUE =========*/

SELECT c.customer_id,CONCAT(c.first_name,' ',c.last_name) AS customer_name,
 COUNT(DISTINCT s.order_id) AS delivered_orders,
 CAST(COALESCE(SUM(s.net_revenue),0) AS DECIMAL(18,2)) AS historical_lifetime_value,
 CAST(COALESCE(SUM(s.net_revenue),0)/NULLIF(COUNT(DISTINCT s.order_id),0) AS DECIMAL(18,2)) AS average_order_value
FROM dbo.customers c
LEFT JOIN dbo.vw_order_line_sales s ON c.customer_id=s.customer_id AND s.status='DELIVERED'
GROUP BY c.customer_id,c.first_name,c.last_name
ORDER BY historical_lifetime_value DESC;

/*============================== Q8. RFM ANALYSIS ===================
 Recency score: 5 means most recent. Frequency/monetary score: 5 means
 highest. Customers with no delivered purchase receive score 0.
=====================================================================*/

WITH customer_rfm AS (
 SELECT c.customer_id,CONCAT(c.first_name,' ',c.last_name) AS customer_name,
        CASE WHEN COUNT(DISTINCT s.order_id)=0 THEN NULL
             ELSE DATEDIFF(DAY,MAX(s.order_date),CAST(GETDATE() AS DATE)) END AS recency_days,
        COUNT(DISTINCT s.order_id) AS frequency,
        COALESCE(SUM(s.net_revenue),0) AS monetary
 FROM dbo.customers c
 LEFT JOIN dbo.vw_order_line_sales s ON c.customer_id=s.customer_id AND s.status='DELIVERED'
 GROUP BY c.customer_id,c.first_name,c.last_name
), scored_buyers AS (
 SELECT *,
        NTILE(5) OVER(ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER(ORDER BY frequency ASC) AS f_score,
        NTILE(5) OVER(ORDER BY monetary ASC) AS m_score
 FROM customer_rfm WHERE frequency>0
)
SELECT r.customer_id,r.customer_name,r.recency_days,r.frequency,
 CAST(r.monetary AS DECIMAL(18,2)) AS monetary,
 COALESCE(s.r_score,0) AS recency_score,
 COALESCE(s.f_score,0) AS frequency_score,
 COALESCE(s.m_score,0) AS monetary_score,
 CASE WHEN s.customer_id IS NULL THEN '000'
      ELSE CONCAT(s.r_score,s.f_score,s.m_score) END AS rfm_score
FROM customer_rfm r LEFT JOIN scored_buyers s ON r.customer_id=s.customer_id
ORDER BY recency_score DESC,frequency_score DESC,monetary_score DESC;

/*============================== Q9. NEW VS RETURNING CUSTOMERS ======*/

WITH first_purchase AS (
 SELECT customer_id,MIN(order_date) AS first_order_date
 FROM dbo.orders WHERE status='DELIVERED' GROUP BY customer_id
), customer_month_type AS (
 SELECT DISTINCT o.customer_id,DATEFROMPARTS(YEAR(o.order_date),MONTH(o.order_date),1) AS order_month,
        CASE WHEN YEAR(o.order_date)=YEAR(f.first_order_date)
                   AND MONTH(o.order_date)=MONTH(f.first_order_date)
             THEN 'New' ELSE 'Returning' END AS customer_type
 FROM dbo.orders o JOIN first_purchase f ON o.customer_id=f.customer_id
 WHERE o.status='DELIVERED'
)
SELECT order_month,
 COUNT(DISTINCT CASE WHEN customer_type='New' THEN customer_id END) AS new_customers,
 COUNT(DISTINCT CASE WHEN customer_type='Returning' THEN customer_id END) AS returning_customers
FROM customer_month_type GROUP BY order_month ORDER BY order_month;

/*============================== Q10. REGION-WISE REVENUE ============*/

SELECT c.region,CAST(SUM(s.net_revenue) AS DECIMAL(18,2)) AS total_revenue,
 COUNT(DISTINCT s.order_id) AS total_orders,COUNT(DISTINCT s.customer_id) AS customers
FROM dbo.vw_order_line_sales s JOIN dbo.customers c ON s.customer_id=c.customer_id
WHERE s.status='DELIVERED' GROUP BY c.region ORDER BY total_revenue DESC;

/*============================== Q11. TOP 5 CITIES ==================*/

SELECT TOP (5) c.city,c.state,CAST(SUM(s.net_revenue) AS DECIMAL(18,2)) AS total_revenue,
 COUNT(DISTINCT s.order_id) AS total_orders
FROM dbo.vw_order_line_sales s JOIN dbo.customers c ON s.customer_id=c.customer_id
WHERE s.status='DELIVERED' GROUP BY c.city,c.state ORDER BY total_revenue DESC;

/*============================== Q12. PAYMENT METHOD SHARE ==========*/

WITH payment_revenue AS (
 SELECT payment_method,SUM(net_revenue) AS revenue
 FROM dbo.vw_order_line_sales WHERE status='DELIVERED' GROUP BY payment_method
)
SELECT payment_method,CAST(revenue AS DECIMAL(18,2)) AS revenue,
 CAST(100.0*revenue/NULLIF(SUM(revenue) OVER(),0) AS DECIMAL(10,2)) AS revenue_share_pct
FROM payment_revenue ORDER BY revenue DESC;

/*============================== Q13. CANCEL / RETURN RATE ===========
 Order-level calculation: each order is counted once.
=====================================================================*/

SELECT COUNT(*) AS total_orders,
 SUM(CASE WHEN status='CANCELLED' THEN 1 ELSE 0 END) AS cancelled_orders,
 SUM(CASE WHEN status='RETURNED' THEN 1 ELSE 0 END) AS returned_orders,
 CAST(100.0*SUM(CASE WHEN status='CANCELLED' THEN 1 ELSE 0 END)/NULLIF(COUNT(*),0) AS DECIMAL(10,2)) AS cancellation_rate_pct,
 CAST(100.0*SUM(CASE WHEN status='RETURNED' THEN 1 ELSE 0 END)/NULLIF(COUNT(*),0) AS DECIMAL(10,2)) AS return_rate_pct,
 CAST(100.0*SUM(CASE WHEN status IN('CANCELLED','RETURNED') THEN 1 ELSE 0 END)/NULLIF(COUNT(*),0) AS DECIMAL(10,2)) AS cancellation_return_rate_pct
FROM dbo.orders;

/*============================== Q14. RUNNING REVENUE TOTAL ==========*/

WITH monthly_revenue AS (
 SELECT DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1) AS month_start,SUM(net_revenue) AS revenue
 FROM dbo.vw_order_line_sales WHERE status='DELIVERED'
 GROUP BY DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1)
)
SELECT month_start,CAST(revenue AS DECIMAL(18,2)) AS monthly_revenue,
 CAST(SUM(revenue) OVER(ORDER BY month_start ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS DECIMAL(18,2)) AS running_revenue
FROM monthly_revenue ORDER BY month_start;

/*============================== Q15. DISCOUNT IMPACT ================
 Effective discount = 1 - (net line revenue / gross line revenue).
 Buckets are based on the actual combined discount effect.
=====================================================================*/
 
WITH discount_lines AS (
 SELECT *,CASE WHEN gross_line_revenue=0 THEN 0
               ELSE 100.0*(gross_line_revenue-net_revenue)/gross_line_revenue END AS effective_discount_pct
 FROM dbo.vw_order_line_sales WHERE status='DELIVERED'
)
SELECT CASE WHEN effective_discount_pct=0 THEN 'No Discount'
            WHEN effective_discount_pct<=10 THEN '1-10%'
            WHEN effective_discount_pct<=20 THEN '11-20%'
            WHEN effective_discount_pct<=30 THEN '21-30%'
            ELSE 'Above 30%' END AS discount_bucket,
 COUNT(DISTINCT order_id) AS total_orders,
 CAST(SUM(gross_line_revenue) AS DECIMAL(18,2)) AS gross_revenue,
 CAST(SUM(net_revenue) AS DECIMAL(18,2)) AS net_revenue,
 CAST(SUM(gross_line_revenue-net_revenue) AS DECIMAL(18,2)) AS discount_amount
FROM discount_lines
GROUP BY CASE WHEN effective_discount_pct=0 THEN 'No Discount'
              WHEN effective_discount_pct<=10 THEN '1-10%'
              WHEN effective_discount_pct<=20 THEN '11-20%'
              WHEN effective_discount_pct<=30 THEN '21-30%'
              ELSE 'Above 30%' END
ORDER BY MIN(effective_discount_pct);

/*============================== Q16. CUSTOMER SEGMENTATION ==========*/

WITH customer_rfm AS (
 SELECT c.customer_id,CONCAT(c.first_name,' ',c.last_name) AS customer_name,
        CASE WHEN COUNT(DISTINCT s.order_id)=0 THEN NULL
             ELSE DATEDIFF(DAY,MAX(s.order_date),CAST(GETDATE() AS DATE)) END AS recency_days,
        COUNT(DISTINCT s.order_id) AS frequency,COALESCE(SUM(s.net_revenue),0) AS monetary
 FROM dbo.customers c
 LEFT JOIN dbo.vw_order_line_sales s ON c.customer_id=s.customer_id AND s.status='DELIVERED'
 GROUP BY c.customer_id,c.first_name,c.last_name
), scored_buyers AS (
 SELECT *,NTILE(5) OVER(ORDER BY recency_days DESC) AS r_score,
          NTILE(5) OVER(ORDER BY frequency ASC) AS f_score,
          NTILE(5) OVER(ORDER BY monetary ASC) AS m_score
 FROM customer_rfm WHERE frequency>0
), segmented AS (
 SELECT r.customer_id,r.customer_name,r.recency_days,r.frequency,r.monetary,
        COALESCE(s.r_score,0) AS r_score,COALESCE(s.f_score,0) AS f_score,COALESCE(s.m_score,0) AS m_score,
        CASE WHEN s.customer_id IS NULL THEN 'No Purchase'
             WHEN s.r_score>=4 AND s.f_score>=4 AND s.m_score>=4 THEN 'Champions'
             WHEN s.r_score>=3 AND s.f_score>=4 THEN 'Loyal Customers'
             WHEN s.r_score=5 AND s.f_score<=2 THEN 'Recent Customers'
             WHEN s.r_score>=3 AND s.f_score<=2 THEN 'Potential Loyalists'
             WHEN s.r_score<=2 AND s.f_score>=3 THEN 'At Risk'
             WHEN s.r_score=1 AND s.f_score=1 THEN 'Lost Customers'
             ELSE 'Needs Attention' END AS customer_segment
 FROM customer_rfm r LEFT JOIN scored_buyers s ON r.customer_id=s.customer_id
)
SELECT customer_segment,COUNT(*) AS customer_count,
 CAST(AVG(monetary) AS DECIMAL(18,2)) AS average_customer_value,
 CAST(SUM(monetary) AS DECIMAL(18,2)) AS segment_revenue
FROM segmented GROUP BY customer_segment ORDER BY customer_count DESC;

-- Q16 detail: one row per customer with their assigned segment.

CREATE OR ALTER VIEW dbo.vw_CustomerRFM_Segmentation
AS
WITH customer_rfm AS (
 SELECT c.customer_id,CONCAT(c.first_name,' ',c.last_name) AS customer_name,
        CASE WHEN COUNT(DISTINCT s.order_id)=0 THEN NULL
             ELSE DATEDIFF(DAY,MAX(s.order_date),CAST(GETDATE() AS DATE)) END AS recency_days,
        COUNT(DISTINCT s.order_id) AS frequency,COALESCE(SUM(s.net_revenue),0) AS monetary
 FROM dbo.customers c LEFT JOIN dbo.vw_order_line_sales s
   ON c.customer_id=s.customer_id AND s.status='DELIVERED'
 GROUP BY c.customer_id,c.first_name,c.last_name
), scored_buyers AS (
 SELECT *,NTILE(5) OVER(ORDER BY recency_days DESC) AS r_score,
          NTILE(5) OVER(ORDER BY frequency ASC) AS f_score,
          NTILE(5) OVER(ORDER BY monetary ASC) AS m_score
 FROM customer_rfm WHERE frequency>0
)
SELECT r.customer_id,r.customer_name,r.recency_days,r.frequency,
 CAST(r.monetary AS DECIMAL(18,2)) AS monetary,
 COALESCE(s.r_score,0) AS r_score,COALESCE(s.f_score,0) AS f_score,COALESCE(s.m_score,0) AS m_score,
 CASE WHEN s.customer_id IS NULL THEN 'No Purchase'
      WHEN s.r_score>=4 AND s.f_score>=4 AND s.m_score>=4 THEN 'Champions'
      WHEN s.r_score>=3 AND s.f_score>=4 THEN 'Loyal Customers'
      WHEN s.r_score=5 AND s.f_score<=2 THEN 'Recent Customers'
      WHEN s.r_score>=3 AND s.f_score<=2 THEN 'Potential Loyalists'
      WHEN s.r_score<=2 AND s.f_score>=3 THEN 'At Risk'
      WHEN s.r_score=1 AND s.f_score=1 THEN 'Lost Customers'
      ELSE 'Needs Attention' END AS rfm_segment
FROM customer_rfm r LEFT JOIN scored_buyers s ON r.customer_id=s.customer_id

SELECT *
FROM dbo.vw_CustomerRFM_Segmentation
ORDER BY monetary DESC;

/*============================== Q17. COHORT RETENTION ================
 Cohort month = month of first Delivered order.
 Activity month = month with a Delivered order. Month 0 is acquisition.
=====================================================================*/

WITH first_purchase AS (
 SELECT customer_id,MIN(order_date) AS first_order_date
 FROM dbo.orders WHERE status='DELIVERED' GROUP BY customer_id
), 
customer_cohorts AS (
 SELECT customer_id,DATEFROMPARTS(YEAR(first_order_date),MONTH(first_order_date),1) AS cohort_month
 FROM first_purchase
), 
customer_activity AS (
 SELECT DISTINCT customer_id,DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1) AS activity_month
 FROM dbo.orders WHERE status='DELIVERED'
), 
cohort_activity AS (
 SELECT cc.cohort_month,ca.activity_month,
        DATEDIFF(MONTH,cc.cohort_month,ca.activity_month) AS cohort_index,ca.customer_id
 FROM customer_cohorts cc JOIN customer_activity ca ON cc.customer_id=ca.customer_id
 WHERE DATEDIFF(
        MONTH,
        cc.cohort_month,
        ca.activity_month
    ) BETWEEN 0 AND 11
), 
cohort_size AS (
 SELECT cohort_month,COUNT(DISTINCT customer_id) AS cohort_customers
 FROM customer_cohorts GROUP BY cohort_month
), 
retention AS (
 SELECT cohort_month,cohort_index,COUNT(DISTINCT customer_id) AS active_customers
 FROM cohort_activity GROUP BY cohort_month,cohort_index
)
SELECT r.cohort_month,cs.cohort_customers,r.cohort_index,r.active_customers,
 CAST(100.0*r.active_customers/NULLIF(cs.cohort_customers,0) AS DECIMAL(10,2)) AS retention_percentage
FROM retention r JOIN cohort_size cs ON r.cohort_month=cs.cohort_month
ORDER BY r.cohort_month,r.cohort_index;

/*============================== Q18. RETENTION PERCENTAGE PIVOT =======
 Static pivot columns Month 0 to Month 11. NULL = not elapsed/not
 observed. Change the CASE columns to extend the reporting horizon.
=====================================================================*/

WITH first_purchase AS (
 SELECT customer_id,MIN(order_date) AS first_order_date
 FROM dbo.orders WHERE status='DELIVERED' GROUP BY customer_id
), 
customer_cohorts AS (
 SELECT customer_id,DATEFROMPARTS(YEAR(first_order_date),MONTH(first_order_date),1) AS cohort_month
 FROM first_purchase
), 
customer_activity AS (
 SELECT DISTINCT customer_id,DATEFROMPARTS(YEAR(order_date),MONTH(order_date),1) AS activity_month
 FROM dbo.orders WHERE status='DELIVERED'
), 
cohort_size AS (
 SELECT cohort_month,COUNT(DISTINCT customer_id) AS cohort_customers
 FROM customer_cohorts GROUP BY cohort_month
), 
cohort_retention AS (
 SELECT cc.cohort_month,DATEDIFF(MONTH,cc.cohort_month,ca.activity_month) AS cohort_index,
        COUNT(DISTINCT ca.customer_id) AS active_customers
 FROM customer_cohorts cc JOIN customer_activity ca ON cc.customer_id=ca.customer_id
 WHERE DATEDIFF(
        MONTH,
        cc.cohort_month,
        ca.activity_month
    ) BETWEEN 0 AND 11
GROUP BY cc.cohort_month,DATEDIFF(MONTH,cc.cohort_month,ca.activity_month)
), 
retention_percentages AS (
 SELECT cr.cohort_month,cr.cohort_index,
        100.0*cr.active_customers/NULLIF(cs.cohort_customers,0) AS retention_pct
 FROM cohort_retention cr JOIN cohort_size cs ON cr.cohort_month=cs.cohort_month
)
SELECT cohort_month,
 CAST(MAX(CASE WHEN cohort_index=0 THEN retention_pct END) AS DECIMAL(10,2)) AS month_1,
 CAST(MAX(CASE WHEN cohort_index=1 THEN retention_pct END) AS DECIMAL(10,2)) AS month_2,
 CAST(MAX(CASE WHEN cohort_index=2 THEN retention_pct END) AS DECIMAL(10,2)) AS month_3,
 CAST(MAX(CASE WHEN cohort_index=3 THEN retention_pct END) AS DECIMAL(10,2)) AS month_4,
 CAST(MAX(CASE WHEN cohort_index=4 THEN retention_pct END) AS DECIMAL(10,2)) AS month_5,
 CAST(MAX(CASE WHEN cohort_index=5 THEN retention_pct END) AS DECIMAL(10,2)) AS month_6,
 CAST(MAX(CASE WHEN cohort_index=6 THEN retention_pct END) AS DECIMAL(10,2)) AS month_7,
 CAST(MAX(CASE WHEN cohort_index=7 THEN retention_pct END) AS DECIMAL(10,2)) AS month_8,
 CAST(MAX(CASE WHEN cohort_index=8 THEN retention_pct END) AS DECIMAL(10,2)) AS month_9,
 CAST(MAX(CASE WHEN cohort_index=9 THEN retention_pct END) AS DECIMAL(10,2)) AS month_10,
 CAST(MAX(CASE WHEN cohort_index=10 THEN retention_pct END) AS DECIMAL(10,2)) AS month_11,
 CAST(MAX(CASE WHEN cohort_index=11 THEN retention_pct END) AS DECIMAL(10,2)) AS month_12
FROM retention_percentages GROUP BY cohort_month ORDER BY cohort_month;

/*============================== Q19. MARKET BASKET ANALYSIS ==========
 Product pairs purchased together in one Delivered order.
 Support    = orders with A and B / all Delivered orders
 Confidence A->B = orders with A and B / orders with A
 Lift A->B  = confidence(A->B) / support(B)
 A lift > 1 means B is more likely when A is purchased than overall.
=====================================================================*/

CREATE OR ALTER VIEW dbo.vw_MarketBasketAnalysis
AS
WITH delivered_orders AS (
 SELECT DISTINCT order_id FROM dbo.orders WHERE status='DELIVERED'
), 
order_product AS (
 SELECT DISTINCT oi.order_id,oi.product_id
 FROM dbo.order_items oi JOIN delivered_orders d ON oi.order_id=d.order_id
), 
total_orders AS (
 SELECT COUNT(*) AS total_order_count FROM delivered_orders
), 
product_counts AS (
 SELECT product_id,COUNT(DISTINCT order_id) AS product_order_count
 FROM order_product GROUP BY product_id
), 
product_pairs AS (
 SELECT a.product_id AS product_a_id,b.product_id AS product_b_id,
        COUNT(DISTINCT a.order_id) AS pair_order_count
 FROM order_product a JOIN order_product b
   ON a.order_id=b.order_id AND a.product_id<b.product_id
 GROUP BY a.product_id,b.product_id
)
SELECT pa.product_name AS product_a,pb.product_name AS product_b,
 pp.pair_order_count,
 CAST(100.0*pp.pair_order_count/NULLIF(t.total_order_count,0) AS DECIMAL(10,2)) AS support_pct,
 CAST(100.0*pp.pair_order_count/NULLIF(ca.product_order_count,0) AS DECIMAL(10,2)) AS confidence_a_to_b_pct,
 CAST((1.0*pp.pair_order_count/NULLIF(ca.product_order_count,0)) /
      NULLIF(1.0*cb.product_order_count/NULLIF(t.total_order_count,0),0) AS DECIMAL(12,3)) AS lift_a_to_b
FROM product_pairs pp
JOIN product_counts ca ON pp.product_a_id=ca.product_id
JOIN product_counts cb ON pp.product_b_id=cb.product_id
JOIN dbo.products pa ON pp.product_a_id=pa.product_id
JOIN dbo.products pb ON pp.product_b_id=pb.product_id
CROSS JOIN total_orders t
Go


-- Optional minimum-frequency filter: add this before ORDER BY above:
-- WHERE pp.pair_order_count >= 10

CREATE OR ALTER VIEW dbo.FactCohortActivity
AS
WITH FirstPurchase AS
(
    SELECT
        customer_id,
        MIN(order_date) AS first_order_date
    FROM dbo.orders
    WHERE status = 'Delivered'
    GROUP BY customer_id
),
CustomerCohort AS
(
    SELECT
        customer_id,
        DATEFROMPARTS(
            YEAR(first_order_date),
            MONTH(first_order_date),
            1
        ) AS cohort_month
    FROM FirstPurchase
),
Activity AS
(
    SELECT DISTINCT
        customer_id,
        DATEFROMPARTS(
            YEAR(order_date),
            MONTH(order_date),
            1
        ) AS activity_month
    FROM dbo.orders
    WHERE status = 'Delivered'
)
SELECT
    CC.customer_id,
    YEAR(CC.cohort_month) AS cohort_year,
    CC.cohort_month,
    A.activity_month,
    DATEDIFF(
        MONTH,
        CC.cohort_month,
        A.activity_month
    ) AS cohort_index
FROM CustomerCohort CC
INNER JOIN Activity A
    ON CC.customer_id = A.customer_id
WHERE YEAR(A.activity_month) = YEAR(CC.cohort_month)
  AND MONTH(A.activity_month) >= MONTH(CC.cohort_month)

SELECT * FROM dbo.FactCohortActivity;


