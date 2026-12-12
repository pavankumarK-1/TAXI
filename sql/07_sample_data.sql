-- ============================================================================
-- FILE: 07_sample_data.sql
-- PURPOSE: Populate all 16 tables with realistic Indian/Karnataka (Tumakuru
--          and Bengaluru) sample data.
-- EXECUTE ON: taxibookingdb (AFTER 02 through 06)
-- ============================================================================

-- 1. CUSTOMERS (10 records)
INSERT INTO customers (full_name, email, phone_number, password_hash, home_address, account_status) VALUES
('Aarav Sharma',      'aarav.sharma@gmail.com',    '9845011101', 'hash_aarav_01',   'SIT Main Road, Tumakuru',            'Active'),
('Ananya Rao',        'ananya.rao@gmail.com',      '9845011102', 'hash_ananya_02',  'SS Puram, Tumakuru',                 'Active'),
('Karthik Gowda',     'karthik.gowda@gmail.com',   '9845011103', 'hash_karthik_03', 'Indiranagar 2nd Stage, Bengaluru',   'Active'),
('Divya Hegde',       'divya.hegde@gmail.com',     '9845011104', 'hash_divya_04',   'Koramangala 4th Block, Bengaluru',   'Active'),
('Rohan Kulkarni',    'rohan.k@gmail.com',         '9845011105', 'hash_rohan_05',   'Batawadi, Tumakuru',                 'Active'),
('SnehaPatil',        'sneha.patil@gmail.com',     '9845011106', 'hash_sneha_06',   'Jayanagar 3rd Block, Bengaluru',     'Active'),
('Vikram Nair',       'vikram.nair@gmail.com',     '9845011107', 'hash_vikram_07',  'Malleshwaram 8th Cross, Bengaluru',  'Active'),
('Meera Deshpande',   'meera.d@gmail.com',         '9845011108', 'hash_meera_08',   'Vidyanagar, Tumakuru',               'Active'),
('Pranav Joshi',      'pranav.joshi@gmail.com',    '9845011109', 'hash_pranav_09',  'Whitefield Main Road, Bengaluru',    'Active'),
('Kavya Shetty',      'kavya.shetty@gmail.com',    '9845011110', 'hash_kavya_10',   'Kyathsandra, Tumakuru',              'Active');

-- 2. DRIVERS (10 records)
-- Drivers 1-6 Available, Drivers 7-9 Busy (active rides), Driver 10 Offline
INSERT INTO drivers (full_name, email, phone_number, password_hash, license_number, availability_status, total_trips) VALUES
('Manjunath Gowda',   'manju.driver@taxi.in',      '9740022201', 'drv_hash_01', 'KA06-2018-001101', 'Available', 3),
('Suresh Kumar',      'suresh.driver@taxi.in',     '9740022202', 'drv_hash_02', 'KA06-2019-001102', 'Available', 2),
('Ramesh Babu',       'ramesh.driver@taxi.in',     '9740022203', 'drv_hash_03', 'KA01-2017-001103', 'Available', 2),
('Prakash Shetty',    'prakash.driver@taxi.in',    '9740022204', 'drv_hash_04', 'KA01-2020-001104', 'Available', 1),
('Mahesh Naik',       'mahesh.driver@taxi.in',     '9740022205', 'drv_hash_05', 'KA06-2019-001105', 'Available', 2),
('Ganesh Murthy',     'ganesh.driver@taxi.in',     '9740022206', 'drv_hash_06', 'KA01-2018-001106', 'Available', 1),
('Harish Reddy',      'harish.driver@taxi.in',     '9740022207', 'drv_hash_07', 'KA01-2021-001107', 'Busy',      1),
('Deepak Raj',        'deepak.driver@taxi.in',     '9740022208', 'drv_hash_08', 'KA06-2020-001108', 'Busy',      0),
('Santosh Kulkarni',  'santosh.driver@taxi.in',    '9740022209', 'drv_hash_09', 'KA01-2019-001109', 'Busy',      0),
('Nagesh Verma',      'nagesh.driver@taxi.in',     '9740022210', 'drv_hash_10', 'KA06-2022-001110', 'Offline',   0);

-- 3. RIDE_CATEGORIES (3 records)
INSERT INTO ride_categories (category_name, base_fare, per_km_rate, per_min_rate, minimum_fare, capacity, description) VALUES
('Mini',  40.00, 12.00, 1.50,  60.00, 4, 'Compact hatchback for quick city commutes'),
('Sedan', 60.00, 16.00, 2.00,  90.00, 4, 'Comfortable sedan with extra boot space'),
('SUV',   90.00, 22.00, 2.50, 130.00, 6, 'Spacious SUV for family and airport trips');

-- 4. VEHICLES (10 records - Karnataka registration formats)
INSERT INTO vehicles (driver_id, category_id, registration_number, model_name, color, manufacturing_year) VALUES
(1,  1, 'KA06AB1021', 'Maruti Swift',        'White',  2021),
(2,  1, 'KA06CD2042', 'Hyundai Grand i10',   'Silver', 2020),
(3,  1, 'KA01EF3083', 'Tata Tiago',          'Grey',   2022),
(4,  1, 'KA01GH4124', 'Maruti WagonR',       'White',  2021),
(5,  2, 'KA06JK5165', 'Maruti Dzire',        'White',  2022),
(6,  2, 'KA01LM6206', 'Honda Amaze',         'Silver', 2021),
(7,  2, 'KA01NP7247', 'Hyundai Aura',        'Black',  2023),
(8,  2, 'KA06QR8288', 'Tata Tigor',          'Blue',   2022),
(9,  3, 'KA01ST9329', 'Toyota Innova Crysta','White',  2023),
(10, 3, 'KA06UV0360', 'Mahindra Marazzo',    'Grey',   2021);

-- 5. ADMINS (2 records)
INSERT INTO admins (full_name, email, phone_number, password_hash, role_level) VALUES
('Rajeshwari Patil', 'rajeshwari.admin@taxi.in', '9900010001', 'adm_hash_01', 'SuperAdmin'),
('Srinivas Rao',     'srinivas.ops@taxi.in',     '9900010002', 'adm_hash_02', 'OperationsAdmin');

-- 6. RIDES (22 records covering Completed, Ongoing, Assigned, Requested, Cancelled)
-- Trigger trg_log_ride_status_change automatically logs initial status into ride_status_history
INSERT INTO rides (customer_id, category_id, pickup_location, drop_location, estimated_distance_km, estimated_duration_min, estimated_fare, status, requested_at, started_at, completed_at) VALUES
-- 12 Completed Rides (ride_id 1..12)
(1,  1, 'SIT Campus, Tumakuru',            'Tumakuru Railway Station',       5.50, 15, 128.50, 'Completed', NOW() - INTERVAL '10 days', NOW() - INTERVAL '10 days' + INTERVAL '5 min', NOW() - INTERVAL '10 days' + INTERVAL '20 min'),
(2,  2, 'SS Puram, Tumakuru',              'Kyathsandra, Tumakuru',          7.00, 18, 208.00, 'Completed', NOW() - INTERVAL '9 days',  NOW() - INTERVAL '9 days'  + INTERVAL '4 min', NOW() - INTERVAL '9 days'  + INTERVAL '22 min'),
(3,  3, 'Indiranagar, Bengaluru',          'Kempegowda Airport, Bengaluru', 38.00, 55, 1063.50,'Completed', NOW() - INTERVAL '8 days',  NOW() - INTERVAL '8 days'  + INTERVAL '6 min', NOW() - INTERVAL '8 days'  + INTERVAL '61 min'),
(4,  1, 'Koramangala, Bengaluru',          'Majestic Bus Stand, Bengaluru', 11.00, 30, 217.00, 'Completed', NOW() - INTERVAL '7 days',  NOW() - INTERVAL '7 days'  + INTERVAL '5 min', NOW() - INTERVAL '7 days'  + INTERVAL '35 min'),
(5,  2, 'Batawadi, Tumakuru',              'Gubbi Gate, Tumakuru',           6.20, 16, 191.20, 'Completed', NOW() - INTERVAL '6 days',  NOW() - INTERVAL '6 days'  + INTERVAL '5 min', NOW() - INTERVAL '6 days'  + INTERVAL '21 min'),
(6,  1, 'Jayanagar, Bengaluru',            'MG Road, Bengaluru',             8.50, 25, 179.50, 'Completed', NOW() - INTERVAL '5 days',  NOW() - INTERVAL '5 days'  + INTERVAL '4 min', NOW() - INTERVAL '5 days'  + INTERVAL '29 min'),
(7,  2, 'Malleshwaram, Bengaluru',         'Electronic City, Bengaluru',    24.00, 50, 544.00, 'Completed', NOW() - INTERVAL '4 days',  NOW() - INTERVAL '4 days'  + INTERVAL '7 min', NOW() - INTERVAL '4 days'  + INTERVAL '57 min'),
(8,  1, 'Vidyanagar, Tumakuru',            'Tumakuru Bus Stand',             4.00, 12, 106.00, 'Completed', NOW() - INTERVAL '3 days',  NOW() - INTERVAL '3 days'  + INTERVAL '3 min', NOW() - INTERVAL '3 days'  + INTERVAL '15 min'),
(9,  3, 'Whitefield, Bengaluru',           'Majestic, Bengaluru',           21.00, 48, 672.00, 'Completed', NOW() - INTERVAL '2 days',  NOW() - INTERVAL '2 days'  + INTERVAL '8 min', NOW() - INTERVAL '2 days'  + INTERVAL '56 min'),
(10, 1, 'Kyathsandra, Tumakuru',           'SIT Campus, Tumakuru',           6.80, 18, 148.60, 'Completed', NOW() - INTERVAL '1 day',   NOW() - INTERVAL '1 day'   + INTERVAL '5 min', NOW() - INTERVAL '1 day'   + INTERVAL '23 min'),
(1,  2, 'Tumakuru Bus Stand',              'Batawadi, Tumakuru',             4.50, 14, 160.00, 'Completed', NOW() - INTERVAL '18 hours',NOW() - INTERVAL '18 hours'+ INTERVAL '4 min', NOW() - INTERVAL '18 hours'+ INTERVAL '18 min'),
(3,  1, 'Indiranagar, Bengaluru',          'Koramangala, Bengaluru',         7.50, 22, 163.00, 'Completed', NOW() - INTERVAL '12 hours',NOW() - INTERVAL '12 hours'+ INTERVAL '5 min', NOW() - INTERVAL '12 hours'+ INTERVAL '27 min'),

-- 2 Ongoing Rides (ride_id 13..14)
(4,  2, 'Koramangala, Bengaluru',          'Whitefield, Bengaluru',         16.00, 40, 396.00, 'Ongoing',   NOW() - INTERVAL '25 min',  NOW() - INTERVAL '18 min', NULL),
(5,  2, 'Batawadi, Tumakuru',              'SS Puram, Tumakuru',             5.00, 15, 170.00, 'Ongoing',   NOW() - INTERVAL '15 min',  NOW() - INTERVAL '10 min', NULL),

-- 1 Assigned Ride (ride_id 15)
(6,  3, 'Jayanagar, Bengaluru',            'Kempegowda Airport, Bengaluru', 42.00, 60, 1164.00,'Assigned',  NOW() - INTERVAL '5 min',   NULL, NULL),

-- 3 Requested Rides (ride_id 16..18) - ready for live booking/assignment demos
(2,  1, 'SS Puram, Tumakuru',              'SIT Campus, Tumakuru',           4.20, 12, 108.40, 'Requested', NOW() - INTERVAL '3 min',   NULL, NULL),
(7,  2, 'Malleshwaram, Bengaluru',         'Indiranagar, Bengaluru',        10.50, 28, 284.00, 'Requested', NOW() - INTERVAL '2 min',   NULL, NULL),
(8,  1, 'Vidyanagar, Tumakuru',            'Kyathsandra, Tumakuru',          7.80, 20, 163.60, 'Requested', NOW() - INTERVAL '1 min',   NULL, NULL),

-- 4 Cancelled Rides (ride_id 19..22)
(9,  2, 'Whitefield, Bengaluru',           'Koramangala, Bengaluru',        15.00, 35, 370.00, 'Cancelled', NOW() - INTERVAL '3 days',  NULL, NULL),
(10, 1, 'Kyathsandra, Tumakuru',           'Tumakuru Bus Stand',             8.00, 20, 166.00, 'Cancelled', NOW() - INTERVAL '2 days',  NULL, NULL),
(2,  1, 'SIT Campus, Tumakuru',            'Batawadi, Tumakuru',             3.50, 10,  97.00, 'Cancelled', NOW() - INTERVAL '1 day',   NULL, NULL),
(4,  3, 'Koramangala, Bengaluru',          'Electronic City, Bengaluru',    14.00, 30, 473.00, 'Cancelled', NOW() - INTERVAL '6 hours', NULL, NULL);

-- 7. DRIVER_ASSIGNMENTS
INSERT INTO driver_assignments (ride_id, driver_id, vehicle_id, assignment_status, assigned_at, responded_at) VALUES
-- Completed assignments
(1,  1, 1, 'Completed', NOW() - INTERVAL '10 days', NOW() - INTERVAL '10 days' + INTERVAL '1 min'),
(2,  5, 5, 'Completed', NOW() - INTERVAL '9 days',  NOW() - INTERVAL '9 days'  + INTERVAL '1 min'),
(3,  9, 9, 'Completed', NOW() - INTERVAL '8 days',  NOW() - INTERVAL '8 days'  + INTERVAL '1 min'),
(4,  3, 3, 'Completed', NOW() - INTERVAL '7 days',  NOW() - INTERVAL '7 days'  + INTERVAL '1 min'),
(5,  5, 5, 'Completed', NOW() - INTERVAL '6 days',  NOW() - INTERVAL '6 days'  + INTERVAL '1 min'),
(6,  4, 4, 'Completed', NOW() - INTERVAL '5 days',  NOW() - INTERVAL '5 days'  + INTERVAL '1 min'),
(7,  6, 6, 'Completed', NOW() - INTERVAL '4 days',  NOW() - INTERVAL '4 days'  + INTERVAL '1 min'),
(8,  2, 2, 'Completed', NOW() - INTERVAL '3 days',  NOW() - INTERVAL '3 days'  + INTERVAL '1 min'),
(9,  7, 7, 'Completed', NOW() - INTERVAL '2 days',  NOW() - INTERVAL '2 days'  + INTERVAL '1 min'),
(10, 1, 1, 'Completed', NOW() - INTERVAL '1 day',   NOW() - INTERVAL '1 day'   + INTERVAL '1 min'),
(11, 2, 2, 'Completed', NOW() - INTERVAL '18 hours',NOW() - INTERVAL '18 hours'+ INTERVAL '1 min'),
(12, 1, 1, 'Completed', NOW() - INTERVAL '12 hours',NOW() - INTERVAL '12 hours'+ INTERVAL '1 min'),
-- Active assignments (each driver has at most 1 active assignment!)
(13, 7, 7, 'Accepted',  NOW() - INTERVAL '24 min',  NOW() - INTERVAL '23 min'),
(14, 8, 8, 'Accepted',  NOW() - INTERVAL '14 min',  NOW() - INTERVAL '13 min'),
(15, 9, 9, 'Pending',   NOW() - INTERVAL '4 min',   NULL),
-- Cancelled assignments
(19, 6, 6, 'Cancelled', NOW() - INTERVAL '3 days',  NOW() - INTERVAL '3 days' + INTERVAL '2 min'),
(20, 2, 2, 'Cancelled', NOW() - INTERVAL '2 days',  NOW() - INTERVAL '2 days' + INTERVAL '2 min'),
(21, 3, 3, 'Rejected',  NOW() - INTERVAL '1 day',   NOW() - INTERVAL '1 day'  + INTERVAL '1 min');

-- 8. FARE_DETAILS (for Completed rides 1..12)
INSERT INTO fare_details (ride_id, base_fare, distance_fare, time_fare, surge_multiplier, tax_amount, discount_amount, total_fare) VALUES
(1,  40.00,  66.00,  22.50, 1.00,  6.43,  0.00, 134.93),
(2,  60.00, 112.00,  36.00, 1.00, 10.40,  0.00, 218.40),
(3,  90.00, 836.00, 137.50, 1.00, 53.18, 50.00,1066.68),
(4,  40.00, 132.00,  45.00, 1.10, 11.94,  0.00, 250.64),
(5,  60.00,  99.20,  32.00, 1.00,  9.56,  0.00, 200.76),
(6,  40.00, 102.00,  37.50, 1.00,  8.98, 20.00, 168.48),
(7,  60.00, 384.00, 100.00, 1.00, 27.20,  0.00, 571.20),
(8,  40.00,  48.00,  18.00, 1.00,  5.30,  0.00, 111.30),
(9,  90.00, 462.00, 120.00, 1.00, 33.60,  0.00, 705.60),
(10, 40.00,  81.60,  27.00, 1.00,  7.43,  0.00, 156.03),
(11, 60.00,  72.00,  28.00, 1.00,  8.00,  0.00, 168.00),
(12, 40.00,  90.00,  33.00, 1.00,  8.15,  0.00, 171.15);

-- 9. PAYMENTS (Success + Failed examples; trigger auto-populates payment_transactions)
INSERT INTO payments (ride_id, customer_id, amount, payment_method, payment_status) VALUES
(1,  1,  134.93, 'UPI',  'Success'),
(2,  2,  218.40, 'Card', 'Success'),
(3,  3, 1066.68, 'Card', 'Success'),
(4,  4,  250.64, 'UPI',  'Success'),
(5,  5,  200.76, 'Cash', 'Success'),
(6,  6,  168.48, 'UPI',  'Success'),
(7,  7,  571.20, 'Card', 'Success'),
(8,  8,  111.30, 'Cash', 'Success'),
(9,  9,  705.60, 'UPI',  'Success'),
(10, 10, 156.03, 'UPI',  'Failed'),   -- First attempt failed
(10, 10, 156.03, 'Cash', 'Success'),  -- Retry via Cash succeeded
(11, 1,  168.00, 'UPI',  'Success'),
(12, 3,  171.15, 'Card', 'Failed');   -- Unpaid ride (only Failed payment exists)

-- 10. CANCELLATIONS (for Rides 19..22)
INSERT INTO cancellations (ride_id, cancelled_by, reason, cancellation_fee) VALUES
(19, 'Customer', 'Booked by mistake, wrong pickup pin',       50.00),
(20, 'Driver',   'Heavy traffic block near Kyathsandra toll',  0.00),
(21, 'Customer', 'Plan postponed',                             0.00),
(22, 'Customer', 'Long wait time for SUV',                     0.00);

-- 11. RATINGS (for Completed Rides 1..10; trigger auto-updates drivers.avg_rating)
INSERT INTO ratings (ride_id, customer_id, driver_id, score, feedback) VALUES
(1,  1, 1, 5, 'Very polite and punctual at SIT gate'),
(2,  2, 5, 5, 'Clean Dzire car and smooth driving'),
(3,  3, 9, 4, 'Comfortable airport ride, slight toll delay'),
(4,  4, 3, 5, 'Knows Bengaluru shortcuts well'),
(5,  5, 5, 4, 'Good ride'),
(6,  6, 4, 5, 'Safe driving and courteous'),
(7,  7, 6, 4, 'AC worked great in traffic'),
(8,  8, 2, 5, 'Quick pickup near Vidyanagar'),
(9,  9, 7, 3, 'Took a longer route via Outer Ring Road'),
(10, 10,1, 5, 'Always reliable');

-- 12. DRIVER_LOCATIONS (10 records across Tumakuru & Bengaluru)
INSERT INTO driver_locations (driver_id, current_area, latitude, longitude) VALUES
(1,  'SIT Campus, Tumakuru',            13.326900, 77.126100),
(2,  'Tumakuru Bus Stand',              13.340900, 77.101000),
(3,  'Koramangala 4th Block, Bengaluru',12.935200, 77.624500),
(4,  'Jayanagar 3rd Block, Bengaluru',  12.929900, 77.584400),
(5,  'SS Puram, Tumakuru',              13.332400, 77.110500),
(6,  'Indiranagar, Bengaluru',          12.978400, 77.640800),
(7,  'Whitefield, Bengaluru',           12.969800, 77.750000),
(8,  'Batawadi, Tumakuru',              13.350200, 77.122000),
(9,  'MG Road, Bengaluru',              12.975600, 77.606600),
(10, 'Kyathsandra, Tumakuru',           13.307500, 77.148900);

-- 13. COMPLAINTS (4 records)
INSERT INTO complaints (ride_id, customer_id, driver_id, category, description, resolution_status) VALUES
(9,  9, 7, 'RouteIssue',       'Driver took a longer ring road route without asking.', 'Open'),
(12, 3, 1, 'AppPayment',       'Card payment failed twice at drop-off.',               'InProgress'),
(3,  3, 9, 'Overcharging',     'Toll charge clarity requested on airport trip.',       'Resolved'),
(19, 9, 6, 'Other',            'Requested waiver for cancellation fee.',               'Closed');

-- 14. LOGIN_HISTORY (12 records)
INSERT INTO login_history (user_role, user_id, ip_address, login_status) VALUES
('Customer', 1, '192.168.1.10', 'Success'),
('Customer', 2, '192.168.1.11', 'Success'),
('Customer', 3, '192.168.1.12', 'Failed'),
('Customer', 3, '192.168.1.12', 'Success'),
('Driver',   1, '10.0.0.21',    'Success'),
('Driver',   5, '10.0.0.22',    'Success'),
('Driver',   7, '10.0.0.23',    'Success'),
('Driver',   9, '10.0.0.24',    'Success'),
('Admin',    1, '172.16.0.5',   'Success'),
('Admin',    2, '172.16.0.6',   'Success'),
('Customer', 4, '192.168.1.15', 'Success'),
('Customer', 5, '192.168.1.16', 'Success');
