-- ---------- Clean views (use olist.db, then Write Changes) ----------

-- V1: One row per order
DROP VIEW IF EXISTS v_orders_clean;
CREATE VIEW v_orders_clean AS
WITH item_totals AS (
  SELECT order_id, COUNT(order_item_id) AS item_count,
         ROUND(SUM(price), 2) AS item_revenue,
         ROUND(SUM(freight_value), 2) AS freight_total
  FROM order_items GROUP BY order_id),
review_scores AS (
  SELECT order_id, ROUND(AVG(review_score), 2) AS review_score
  FROM order_reviews GROUP BY order_id),
payment_totals AS (
  SELECT order_id, ROUND(SUM(payment_value), 2) AS total_paid
  FROM order_payments GROUP BY order_id)
SELECT o.order_id, o.customer_id, o.order_status,
       DATE(o.order_purchase_timestamp) AS purchase_date,
       DATE(o.order_delivered_customer_date) AS delivered_date,
       DATE(o.order_estimated_delivery_date) AS estimated_date,
       CAST(julianday(o.order_delivered_customer_date)
          - julianday(o.order_purchase_timestamp) AS INTEGER) AS delivery_days,
       CASE WHEN julianday(o.order_delivered_customer_date) IS NULL THEN NULL
            WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1
            ELSE 0 END AS is_late,
       COALESCE(i.item_count, 0) AS item_count,
       COALESCE(i.item_revenue, 0) AS item_revenue,
       COALESCE(i.freight_total, 0) AS freight_total,
       r.review_score,
       p.total_paid
FROM orders o
LEFT JOIN item_totals i ON o.order_id = i.order_id
LEFT JOIN review_scores r ON o.order_id = r.order_id
LEFT JOIN payment_totals p ON o.order_id = p.order_id;

-- V2: One row per order item, with the English category name
DROP VIEW IF EXISTS v_order_items_clean;
CREATE VIEW v_order_items_clean AS
SELECT oi.order_id, oi.order_item_id, oi.product_id, oi.seller_id,
       oi.price, oi.freight_value,
       COALESCE(t.product_category_name_english, 'unknown') AS category
FROM order_items oi
LEFT JOIN products p ON oi.product_id = p.product_id
LEFT JOIN category_translation t ON p.product_category_name = t.product_category_name;

-- View checks (the pairs of numbers must be equal)
SELECT (SELECT COUNT(*) FROM v_orders_clean) AS view_orders,
       (SELECT COUNT(*) FROM orders) AS orders,
       (SELECT COUNT(*) FROM v_order_items_clean) AS view_items,
       (SELECT COUNT(*) FROM order_items) AS items;


-- ----------  Real findings (use olist.db) ----------

-- R1: How does delivered revenue change month by month?
-- Definition: revenue = item_revenue of delivered orders, grouped by purchase month.
WITH monthly AS (
  SELECT SUBSTR(purchase_date, 1, 7) AS month,
         ROUND(SUM(item_revenue), 2) AS revenue
  FROM v_orders_clean
  WHERE order_status = 'delivered'
  GROUP BY month
)
SELECT month, revenue,
       ROUND(SUM(revenue) OVER (ORDER BY month), 2) AS running_revenue,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
             / LAG(revenue) OVER (ORDER BY month), 1) AS mom_pct
FROM monthly
ORDER BY month;

-- R2: Which seller earns the most delivered revenue in each state?
-- Definition: delivered orders only, ranked within each seller state.
WITH top_sell AS (
  SELECT s.seller_state, s.seller_id,
         ROUND(SUM(vi.price), 2) AS revenue
  FROM sellers s
  JOIN v_order_items_clean vi ON s.seller_id = vi.seller_id
  JOIN v_orders_clean vo ON vi.order_id = vo.order_id
  WHERE vo.order_status = 'delivered'
  GROUP BY s.seller_state, s.seller_id
),
ranked AS (
  SELECT seller_state, seller_id, revenue,
         ROW_NUMBER() OVER (PARTITION BY seller_state
                            ORDER BY revenue DESC, seller_id) AS rn
  FROM top_sell
)
SELECT seller_state, seller_id, revenue
FROM ranked
WHERE rn = 1
ORDER BY revenue DESC;

-- R3: What share of real customers ordered more than once?
-- Definition: real customer = customer_unique_id, since customer_id is created per order.
WITH customer_group AS (
  SELECT c.customer_unique_id AS id_unique,
         COUNT(DISTINCT o.order_id) AS unique_order
  FROM customers c
  JOIN orders o ON c.customer_id = o.customer_id
  GROUP BY c.customer_unique_id
)
SELECT COUNT(*) AS customers,
       SUM(CASE WHEN unique_order > 1 THEN 1 ELSE 0 END) AS repeat_customers,
       ROUND(100.0 * SUM(CASE WHEN unique_order > 1 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_repeat
FROM customer_group;

-- R4: Which customer states have the slowest delivery?
-- Definition: delivered orders with a delivery date, states with at least 100 orders.
SELECT c.customer_state,
       COUNT(*) AS orders,
       ROUND(AVG(vo.delivery_days), 1) AS avg_days
FROM v_orders_clean vo
JOIN customers c ON vo.customer_id = c.customer_id
WHERE vo.order_status = 'delivered'
  AND vo.delivery_days IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(*) >= 100
ORDER BY avg_days DESC
LIMIT 5;