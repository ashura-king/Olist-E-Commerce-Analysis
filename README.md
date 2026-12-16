Olist E-Commerce Analysis: SQL and Power BI

Analysis of about 100,000 Brazilian e-commerce orders (2016 to 2018) using SQL joins, CTEs, window functions and clean views. A Power BI dashboard is the next step.

Dashboard: coming soon

Business questions
How does delivered revenue change month by month?
Which seller earns the most delivered revenue in each state?
What share of real customers ordered more than once?
Which states receive their orders the slowest?
How often are deliveries late, and do late deliveries get lower review scores?
Dataset
Name: Brazilian E-Commerce Public Dataset by Olist
Source: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
License: [copy the license name from the Kaggle page]
About the data: real commercial data from the Olist store, anonymized. Company and partner names in the review text were replaced.
Data files are not included in this repository. Download them from Kaggle (link above).

Tables used (8 of the 9 files; the geolocation file was skipped):

Table	One row per
orders	order
customers	customer ID (one per order)
order_items	item in an order
order_payments	payment on an order
order_reviews	review
products	product
sellers	seller
category_translation	Portuguese to English category name
Tools

SQLite, DB Browser for SQLite, SQL (joins, CTEs, window functions, views). Power BI is planned for the dashboard.

Approach
Imported the 8 CSV files into SQLite and checked row counts and column types.
Defined the terms used throughout: revenue = sum of item price (freight excluded) for delivered orders, and a real customer = customer_unique_id, because customer_id is created per order.
Built two clean views:
v_orders_clean: one row per order, with delivery days, a late flag, item revenue, average review score and total paid.
v_order_items_clean: one row per order item, with the English category name.
Answered the business questions with CTEs and window functions.
Row multiplication (the main trap)

An order can have several items, several payments and sometimes several reviews. Joining all of these tables to orders at once multiplies the rows, so any sum is inflated. For example, [x] total paid was reported when payments were joined to items, against [y] when each table was summarized to one row per order first. The views avoid this by summarizing each many-side table before joining.

Key findings

Replace the brackets with your own numbers.

Question	Finding
Revenue trend	Delivered revenue peaked in [month] at [amount]. The biggest drop was [x]% in [month], based on [n] orders.
Top sellers	The highest-revenue state is [state]. Its top seller earned [amount].
Repeat customers	Only [x]% of customers ordered more than once ([repeat] of [customers]), so growth depends on winning new customers.
Delivery speed	The slowest states are [state 1], [state 2] and [state 3], averaging [x] to [y] days.
Lateness and reviews	[x]% of delivered orders arrived late. Late orders averaged [a] stars against [b] for on-time orders.
How to reproduce
Download the dataset from Kaggle and unzip it.
In DB Browser for SQLite, create a new database and import the 8 CSV files as tables named orders, customers, order_items, order_payments, order_reviews, products, sellers and category_translation. Tick Column names in first line.
Run sql/01_create_views.sql, then click Write Changes.
Run the queries in sql/02_business_questions.sql one at a time.

Window functions need SQLite 3.25 or newer.

Project structure
text
olist-sql-powerbi-analysis/
├── README.md
├── .gitignore
├── sql/
│   ├── 01_create_views.sql
│   ├── 02_business_questions.sql
│   └── practice/            learning notes (basics, joins, advanced SQL)
├── results/                 small CSV exports of query results
└── images/                  schema sketch and result screenshots
Data notes and limitations
Blank cells in the CSV files may be stored as empty text instead of NULL, so missing-value checks test both.
[x] review rows belong to orders that have more than one review. The views use the average score per order.
Some products have no category, or a category with no English name. They are labeled unknown instead of being dropped.
The data covers 2016 to 2018 and one marketplace, so results describe that period only.
Delivery lateness compares the delivered date with the estimated date, and only orders with a delivery date are counted.
Credits

Dataset by Olist, published on Kaggle. Analysis by Denzel Jay Benjamin.
