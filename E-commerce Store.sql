

DROP DATABASE IF EXISTS ecommerce_store;
CREATE DATABASE ecommerce_store CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ecommerce_store;

-- ---------------------
-- Lookup / reference tables (for ENUM replacements)
-- ---------------------
DROP TABLE IF EXISTS order_statuses;
CREATE TABLE order_statuses (
    order_status_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(255)
) ENGINE=InnoDB;

DROP TABLE IF EXISTS payment_methods;
CREATE TABLE payment_methods (
    payment_method_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(255)
) ENGINE=InnoDB;

DROP TABLE IF EXISTS payment_statuses;
CREATE TABLE payment_statuses (
    payment_status_id TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(255)
) ENGINE=InnoDB;

DROP TABLE IF EXISTS shipping_methods;
CREATE TABLE shipping_methods (
    shipping_method_id SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(150),
    description VARCHAR(255)
) ENGINE=InnoDB;

-- Optional countries table (useful for validation / shipping APIs)
DROP TABLE IF EXISTS countries;
CREATE TABLE countries (
    country_code CHAR(2) PRIMARY KEY, -- ISO2 code
    name VARCHAR(150) NOT NULL
) ENGINE=InnoDB;

-- ---------------------
-- Core tables
-- ---------------------
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS inventory;
DROP TABLE IF EXISTS warehouses;
DROP TABLE IF EXISTS product_categories;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS suppliers;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS customer_addresses;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS product_reviews;
DROP TABLE IF EXISTS audit_logs;
DROP TABLE IF EXISTS users;

-- Users (staff/admin) -- optional: used for created_by/updated_by auditing
CREATE TABLE users (
    user_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(150) NOT NULL UNIQUE,
    full_name VARCHAR(200),
    email VARCHAR(255) UNIQUE,
    password_hash VARCHAR(255),
    is_active TINYINT(1) DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Customers
CREATE TABLE customers (
    customer_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    phone VARCHAR(32),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Addresses (One customer can have many addresses). country_code references countries (optional)
CREATE TABLE customer_addresses (
    address_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    customer_id INT UNSIGNED NOT NULL,
    address_line1 VARCHAR(255) NOT NULL,
    address_line2 VARCHAR(255),
    city VARCHAR(100) NOT NULL,
    state VARCHAR(100),
    postal_code VARCHAR(20),
    country_code CHAR(2),
    is_primary TINYINT(1) DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (country_code) REFERENCES countries(country_code) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Categories
CREATE TABLE categories (
    category_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    active TINYINT(1) DEFAULT 1
) ENGINE=InnoDB;

-- Suppliers
CREATE TABLE suppliers (
    supplier_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    contact_email VARCHAR(255),
    contact_phone VARCHAR(32),
    address VARCHAR(255),
    active TINYINT(1) DEFAULT 1
) ENGINE=InnoDB;

-- Products
CREATE TABLE products (
    product_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    sku VARCHAR(64) NOT NULL UNIQUE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    price DECIMAL(10,2) NOT NULL,
    weight_kg DECIMAL(6,3),
    supplier_id INT UNSIGNED,
    active TINYINT(1) DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Product <-> Category (Many-to-Many)
CREATE TABLE product_categories (
    product_id INT UNSIGNED NOT NULL,
    category_id INT UNSIGNED NOT NULL,
    PRIMARY KEY (product_id, category_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (category_id) REFERENCES categories(category_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Warehouses
CREATE TABLE warehouses (
    warehouse_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    location VARCHAR(255)
) ENGINE=InnoDB;

-- Inventory: track stock per location. last_restocked defaults to CURRENT_TIMESTAMP
CREATE TABLE inventory (
    inventory_id INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    product_id INT UNSIGNED NOT NULL,
    warehouse_id INT UNSIGNED NOT NULL,
    quantity INT NOT NULL DEFAULT 0,
    last_restocked TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY ux_product_warehouse (product_id, warehouse_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (warehouse_id) REFERENCES warehouses(warehouse_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Orders (no longer contains payment_id to avoid circular FK)
CREATE TABLE orders (
    order_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    customer_id INT UNSIGNED NOT NULL,
    order_status_id TINYINT UNSIGNED NOT NULL DEFAULT 1,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    shipping_address_id INT UNSIGNED,
    billing_address_id INT UNSIGNED,
    shipping_method_id SMALLINT UNSIGNED,
    total_amount DECIMAL(12,2) DEFAULT 0.00,
    created_by BIGINT UNSIGNED, -- references users.user_id (optional)
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (shipping_address_id) REFERENCES customer_addresses(address_id) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY (billing_address_id) REFERENCES customer_addresses(address_id) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY (order_status_id) REFERENCES order_statuses(order_status_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (shipping_method_id) REFERENCES shipping_methods(shipping_method_id) ON DELETE SET NULL ON UPDATE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(user_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_orders_customer_date ON orders (customer_id, order_date);

-- Order Items
CREATE TABLE order_items (
    order_id BIGINT UNSIGNED NOT NULL,
    product_id INT UNSIGNED NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    quantity INT UNSIGNED NOT NULL,
    line_total DECIMAL(12,2) NOT NULL,
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_order_items_product ON order_items (product_id);

-- Payments (authoritative link to orders; one payment per order enforced by unique index)
CREATE TABLE payments (
    payment_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    order_id BIGINT UNSIGNED NOT NULL,
    payment_method_id TINYINT UNSIGNED NOT NULL,
    payment_status_id TINYINT UNSIGNED NOT NULL DEFAULT 1,
    amount DECIMAL(12,2) NOT NULL,
    transaction_reference VARCHAR(255),
    paid_at TIMESTAMP NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (payment_method_id) REFERENCES payment_methods(payment_method_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (payment_status_id) REFERENCES payment_statuses(payment_status_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    UNIQUE KEY ux_payments_order (order_id)
) ENGINE=InnoDB;

-- Product Reviews (one customer can review many products). Add idx on product_id
CREATE TABLE product_reviews (
    review_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    product_id INT UNSIGNED NOT NULL,
    customer_id INT UNSIGNED NOT NULL,
    rating TINYINT UNSIGNED NOT NULL CHECK (rating BETWEEN 1 AND 5),
    title VARCHAR(255),
    body TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY ux_product_customer (product_id, customer_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_product_reviews_product ON product_reviews (product_id);

-- Audit / Logs (optional)
CREATE TABLE audit_logs (
    log_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    entity VARCHAR(100),
    entity_id VARCHAR(64),
    action VARCHAR(50),
    performed_by VARCHAR(100),
    details JSON,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------
-- Useful Indexes (additional)
-- ---------------------
CREATE INDEX idx_products_sku_name ON products (sku, name(100));
CREATE INDEX idx_inventory_product ON inventory (product_id);

-- ---------------------
-- Seed lookup tables with common values (optional but helpful)
-- ---------------------
INSERT INTO order_statuses (code, description) VALUES
    ('pending', 'Pending payment or processing'),
    ('paid', 'Payment received'),
    ('shipped', 'Shipped to customer'),
    ('completed', 'Completed / delivered'),
    ('cancelled', 'Cancelled'),
    ('refunded', 'Refunded');

INSERT INTO payment_methods (code, description) VALUES
    ('card', 'Card Payment'),
    ('paypal', 'PayPal'),
    ('bank_transfer', 'Bank Transfer'),
    ('cash_on_delivery', 'Cash on Delivery');

INSERT INTO payment_statuses (code, description) VALUES
    ('initiated', 'Payment initiated'),
    ('successful', 'Payment successful'),
    ('failed', 'Payment failed'),
    ('refunded', 'Payment refunded');

INSERT INTO shipping_methods (code, name, description) VALUES
    ('standard', 'Standard Shipping', 'Economic shipping option'),
    ('express', 'Express Shipping', 'Faster delivery'),
    ('pickup', 'Store Pickup', 'Customer pickup from store');

-- Example country seed (optional)
INSERT IGNORE INTO countries (country_code, name) VALUES
    ('KE', 'Kenya'),
    ('US', 'United States'),
    ('GB', 'United Kingdom');

-- ---------------------
-- Example Data (optional)
-- ---------------------
-- INSERT INTO customers (first_name, last_name, email) VALUES ('John','Doe','john@example.com');
-- INSERT INTO suppliers (name) VALUES ('Acme Supplies Ltd');
-- INSERT INTO categories (name) VALUES ('Electronics'),('Accessories');
-- INSERT INTO products (sku, name, price, supplier_id) VALUES ('SKU-1000','Laptop Model X',1200.00,1);
-- INSERT INTO product_categories (product_id, category_id) VALUES (1,1);
-- INSERT INTO warehouses (name, location) VALUES ('Main WH', 'Nairobi');
-- INSERT INTO inventory (product_id, warehouse_id, quantity) VALUES (1,1,50);


