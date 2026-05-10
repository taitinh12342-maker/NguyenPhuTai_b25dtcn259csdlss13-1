CREATE DATABASE RikkeiClinicDB;
USE RikkeiClinicDB;

CREATE TABLE Patients (
    patient_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    phone VARCHAR(15) UNIQUE NOT NULL,
    date_of_birth DATE
);

CREATE TABLE Employees (
    employee_id INT PRIMARY KEY,
    full_name VARCHAR(100),
    position VARCHAR(50),
    salary DECIMAL(18,2)
);

CREATE TABLE Departments (
    dept_id INT PRIMARY KEY,
    dept_name VARCHAR(100)
);

CREATE TABLE Beds (
    bed_id INT PRIMARY KEY,
    dept_id INT,
    patient_id INT NULL,
    FOREIGN KEY (dept_id) REFERENCES Departments(dept_id),
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

CREATE TABLE Appointments (
    appointment_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT,
    doctor_id INT,
    appointment_date DATETIME,
    status VARCHAR(20) DEFAULT 'Pending',
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id),
    FOREIGN KEY (doctor_id) REFERENCES Employees(employee_id)
);

CREATE TABLE Inventory (
    item_id INT PRIMARY KEY,
    item_name VARCHAR(100),
    stock_quantity INT DEFAULT 0
);

CREATE TABLE Medicines (
    medicine_id INT PRIMARY KEY,
    name VARCHAR(100),
    price DECIMAL(18,2),
    stock INT DEFAULT 0
);

CREATE TABLE Patient_Invoices (
    patient_id INT PRIMARY KEY,
    total_due DECIMAL(18,2) DEFAULT 0,
    last_updated DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

CREATE TABLE Products (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(150),
    price DECIMAL(18,2),
    stock INT DEFAULT 0
);

CREATE TABLE Services (
    service_id INT PRIMARY KEY,
    name VARCHAR(100),
    price DECIMAL(18,2)
);

CREATE TABLE Wallets (
    patient_id INT PRIMARY KEY,
    balance DECIMAL(18,2) DEFAULT 0,
    status VARCHAR(20) DEFAULT 'Active',
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

CREATE TABLE Service_Usages (
    usage_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT,
    service_id INT,
    actual_price DECIMAL(18,2),
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id),
    FOREIGN KEY (service_id) REFERENCES Services(service_id)
);

INSERT INTO Patients VALUES
(1,'Nguyen Van An','0901111222','1990-05-15'),
(2,'Tran Thi Binh','0912222333','1985-08-20'),
(3,'Le Hoang Cuong','0923333444','2000-12-01');

INSERT INTO Employees VALUES
(101,'Dr Hoang Minh','Doctor',20000),
(102,'Dr Lan Anh','Doctor',25000),
(103,'Nurse Thu Ha','Nurse',12000);

INSERT INTO Departments VALUES
(1,'Khoa Ngoai'),
(2,'Khoa Noi'),
(3,'Khoa ICU');

INSERT INTO Beds VALUES
(101,1,1),
(201,2,NULL),
(301,3,2);

INSERT INTO Appointments(patient_id,doctor_id,appointment_date,status) VALUES
(1,101,'2026-06-10 08:30:00','Pending'),
(2,102,'2026-05-01 09:00:00','Completed'),
(3,101,'2026-05-02 10:00:00','Cancelled');

INSERT INTO Medicines VALUES
(1,'Amoxicillin 500mg',15000,100),
(2,'Panadol Extra',5000,5);

INSERT INTO Patient_Invoices VALUES
(1,1500000,NOW()),
(2,0,NOW()),
(3,0,NOW());

INSERT INTO Services VALUES
(1,'Sieu am o bung',200000),
(2,'Xet nghiem mau',150000),
(3,'Chup X-Quang',250000);

INSERT INTO Wallets VALUES
(1,500000,'Active'),
(2,50000,'Active'),
(3,1000000,'Inactive');

DELIMITER //

CREATE PROCEDURE sp_CreateAppointment(
    IN p_patient INT,
    IN p_doctor INT,
    IN p_date DATETIME
)
BEGIN
    INSERT INTO Appointments(patient_id,doctor_id,appointment_date,status)
    VALUES(p_patient,p_doctor,p_date,'Pending');
END$$

DELIMITER ;

DELIMITER //

CREATE PROCEDURE sp_PayService(
    IN p_patient INT,
    IN p_service INT
)
BEGIN
    DECLARE v_price DECIMAL(18,2);
    DECLARE v_balance DECIMAL(18,2);
    DECLARE v_status VARCHAR(20);

    SELECT price INTO v_price
    FROM Services WHERE service_id=p_service;

    SELECT balance,status INTO v_balance,v_status
    FROM Wallets WHERE patient_id=p_patient;

    IF v_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT='Wallet inactive';
    END IF;

    IF v_balance < v_price THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT='Not enough balance';
    END IF;

    UPDATE Wallets
    SET balance=balance-v_price
    WHERE patient_id=p_patient;

    INSERT INTO Service_Usages(patient_id,service_id,actual_price)
    VALUES(p_patient,p_service,v_price);
END$$

DELIMITER ;

DELIMITER //

CREATE PROCEDURE sp_ReleaseBed(IN p_patient INT)
BEGIN
    DECLARE v_due DECIMAL(18,2);

    SELECT total_due INTO v_due
    FROM Patient_Invoices
    WHERE patient_id=p_patient;

    IF v_due>0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT='Patient still owes money';
    END IF;

    UPDATE Beds
    SET patient_id=NULL
    WHERE patient_id=p_patient;
END//

DELIMITER ;
DELIMITER //

CREATE TRIGGER trg_UpdateInvoice
AFTER INSERT ON Service_Usages
FOR EACH ROW
BEGIN
    UPDATE Patient_Invoices
    SET total_due=total_due+NEW.actual_price,
        last_updated=NOW()
    WHERE patient_id=NEW.patient_id;
END//

DELIMITER ;

DELIMITER //

CREATE TRIGGER trg_LowMedicine
AFTER UPDATE ON Medicines
FOR EACH ROW
BEGIN
    IF NEW.stock<10 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT='Medicine stock low!';
    END IF;
END//

DELIMITER ;

CREATE VIEW vw_TodayAppointments AS
SELECT
    a.appointment_id,
    p.full_name AS patient,
    e.full_name AS doctor,
    a.appointment_date,
    a.status
FROM Appointments a
JOIN Patients p ON a.patient_id=p.patient_id
JOIN Employees e ON a.doctor_id=e.employee_id
WHERE DATE(a.appointment_date)=CURDATE();

SELECT p.full_name,b.bed_id,d.dept_name
FROM Beds b
JOIN Patients p ON b.patient_id=p.patient_id
JOIN Departments d ON b.dept_id=d.dept_id;

SELECT p.full_name,SUM(actual_price) AS total_spent
FROM Service_Usages s
JOIN Patients p ON s.patient_id=p.patient_id
GROUP BY p.full_name;

SELECT p.full_name,i.total_due
FROM Patient_Invoices i
JOIN Patients p ON i.patient_id=p.patient_id
WHERE total_due>0;