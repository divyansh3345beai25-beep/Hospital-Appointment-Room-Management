-- =====================================================================
-- Hospital Appointment & Room Management System
-- Consolidated database: Phase 2 (schema) + Phase 3 (BCNF, sample data)
--                        + Phase 4 (stored programs)
-- Target: MySQL 8.0.16 or later (CHECK constraints are enforced)
-- Run top to bottom in MySQL Workbench.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS HospitalManagement;
USE HospitalManagement;

-- ---------------------------------------------------------------------
-- Clean re-run support (children first)
-- ---------------------------------------------------------------------
DROP TRIGGER   IF EXISTS BeforeAppointmentInsert;
DROP TRIGGER   IF EXISTS BeforeRoomBookingInsert;
DROP PROCEDURE IF EXISTS AppointmentStatusReport;
DROP PROCEDURE IF EXISTS RoomBookingChargeSummary;
DROP PROCEDURE IF EXISTS BookPatientAppointment;
DROP PROCEDURE IF EXISTS ConfirmRoomBooking;
DROP FUNCTION  IF EXISTS CalculateRoomCharge;
DROP FUNCTION  IF EXISTS GetDoctorAppointmentCount;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS Payment;
DROP TABLE IF EXISTS Admission;
DROP TABLE IF EXISTS Room_Booking;
DROP TABLE IF EXISTS Appointment;
DROP TABLE IF EXISTS Doctor_Department;
DROP TABLE IF EXISTS Room;
DROP TABLE IF EXISTS Room_Type;
DROP TABLE IF EXISTS Doctor;
DROP TABLE IF EXISTS Department;
DROP TABLE IF EXISTS Patient_Contact;
DROP TABLE IF EXISTS Patient;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- TABLES (11 relations)
-- ---------------------------------------------------------------------
CREATE TABLE Patient (
    PatientID        INT AUTO_INCREMENT PRIMARY KEY,
    FirstName        VARCHAR(80)  NOT NULL,
    LastName         VARCHAR(80)  NOT NULL,
    DateOfBirth      DATE,
    Gender           VARCHAR(20),
    HouseStreet      VARCHAR(180),
    City             VARCHAR(80),
    State            VARCHAR(80),
    PINCode          VARCHAR(12),
    RegistrationDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- Added because the Phase 4 procedure BookPatientAppointment checks it
    PatientStatus    ENUM('Active','Inactive') NOT NULL DEFAULT 'Active'
) ENGINE=InnoDB;

CREATE TABLE Patient_Contact (
    PatientID     INT NOT NULL,
    ContactNumber VARCHAR(20) NOT NULL,
    PRIMARY KEY (PatientID, ContactNumber),
    CONSTRAINT fk_pc_patient FOREIGN KEY (PatientID)
        REFERENCES Patient(PatientID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Department (
    DepartmentID     INT AUTO_INCREMENT PRIMARY KEY,
    DepartmentName   VARCHAR(120) NOT NULL UNIQUE,
    Description      VARCHAR(255),
    DepartmentStatus ENUM('Active','Inactive') NOT NULL DEFAULT 'Active'
) ENGINE=InnoDB;

CREATE TABLE Doctor (
    DoctorID        INT AUTO_INCREMENT PRIMARY KEY,
    FirstName       VARCHAR(80)  NOT NULL,
    LastName        VARCHAR(80)  NOT NULL,
    Qualification   VARCHAR(120) NOT NULL,
    ExperienceYears INT NOT NULL CHECK (ExperienceYears >= 0),
    Specialization  VARCHAR(120) NOT NULL,
    ConsultationFee DECIMAL(10,2) NOT NULL CHECK (ConsultationFee >= 0),
    ContactNumber   VARCHAR(20)  NOT NULL,
    Email           VARCHAR(254) NOT NULL UNIQUE,
    DoctorStatus    ENUM('Active','Inactive') NOT NULL DEFAULT 'Active'
) ENGINE=InnoDB;

CREATE TABLE Doctor_Department (
    DoctorID         INT NOT NULL,
    DepartmentID     INT NOT NULL,
    AssignmentDate   DATE NOT NULL,
    AssignmentStatus ENUM('Active','Inactive') NOT NULL DEFAULT 'Active',
    PRIMARY KEY (DoctorID, DepartmentID),
    CONSTRAINT fk_dd_doctor FOREIGN KEY (DoctorID)
        REFERENCES Doctor(DoctorID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_dd_department FOREIGN KEY (DepartmentID)
        REFERENCES Department(DepartmentID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Appointment (
    AppointmentID     INT AUTO_INCREMENT PRIMARY KEY,
    PatientID         INT NOT NULL,
    DoctorID          INT NOT NULL,
    AppointmentDate   DATE NOT NULL,
    AppointmentTime   TIME NOT NULL,
    ReasonForVisit    VARCHAR(255),
    BookingTimestamp  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    AppointmentStatus ENUM('Scheduled','Completed','Cancelled','No-show')
                      NOT NULL DEFAULT 'Scheduled',
    CONSTRAINT fk_appointment_patient FOREIGN KEY (PatientID)
        REFERENCES Patient(PatientID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_appointment_doctor FOREIGN KEY (DoctorID)
        REFERENCES Doctor(DoctorID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Room_Type (
    RoomTypeID        INT AUTO_INCREMENT PRIMARY KEY,
    TypeName          VARCHAR(100) NOT NULL UNIQUE,
    Description       VARCHAR(255),
    StandardDailyRate DECIMAL(10,2) NOT NULL CHECK (StandardDailyRate >= 0),
    Capacity          INT NOT NULL DEFAULT 1 CHECK (Capacity > 0),
    RoomTypeStatus    ENUM('Active','Inactive') NOT NULL DEFAULT 'Active'
) ENGINE=InnoDB;

CREATE TABLE Room (
    RoomID      INT AUTO_INCREMENT PRIMARY KEY,
    RoomTypeID  INT NOT NULL,
    RoomNumber  VARCHAR(20) NOT NULL UNIQUE,
    FloorNumber INT NOT NULL,
    RoomStatus  ENUM('Available','Reserved','Occupied','Maintenance')
                NOT NULL DEFAULT 'Available',
    CONSTRAINT fk_room_type FOREIGN KEY (RoomTypeID)
        REFERENCES Room_Type(RoomTypeID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Room_Booking (
    RoomBookingID INT AUTO_INCREMENT PRIMARY KEY,
    PatientID     INT NOT NULL,
    RoomID        INT NOT NULL,
    BookingDate   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    AdmissionDate DATE NOT NULL,
    ExpectedDays  INT NOT NULL CHECK (ExpectedDays > 0),
    BookingStatus ENUM('Requested','Confirmed','Cancelled','Completed')
                  NOT NULL DEFAULT 'Requested',
    CONSTRAINT fk_booking_patient FOREIGN KEY (PatientID)
        REFERENCES Patient(PatientID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_booking_room FOREIGN KEY (RoomID)
        REFERENCES Room(RoomID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Admission (
    AdmissionID           INT AUTO_INCREMENT PRIMARY KEY,
    RoomBookingID         INT NOT NULL UNIQUE,
    AdmissionDate         DATE NOT NULL,
    ExpectedDischargeDate DATE NOT NULL,
    ActualDischargeDate   DATE,
    AdmissionStatus       ENUM('Admitted','Discharged','Cancelled')
                          NOT NULL DEFAULT 'Admitted',
    CONSTRAINT chk_expected_discharge CHECK (ExpectedDischargeDate >= AdmissionDate),
    CONSTRAINT chk_actual_discharge   CHECK (ActualDischargeDate IS NULL
                                             OR ActualDischargeDate >= AdmissionDate),
    CONSTRAINT fk_admission_booking FOREIGN KEY (RoomBookingID)
        REFERENCES Room_Booking(RoomBookingID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Payment (
    PaymentID            INT AUTO_INCREMENT PRIMARY KEY,
    AppointmentID        INT NULL UNIQUE,
    RoomBookingID        INT NULL UNIQUE,
    PaymentDate          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Amount               DECIMAL(10,2) NOT NULL CHECK (Amount > 0),
    PaymentMethod        ENUM('Cash','Card','UPI','Bank Transfer') NOT NULL,
    PaymentStatus        ENUM('Pending','Paid','Failed','Refunded')
                         NOT NULL DEFAULT 'Pending',
    TransactionReference VARCHAR(100) NULL UNIQUE,
    CONSTRAINT chk_payment_exactly_one_source CHECK (
        (AppointmentID IS NOT NULL AND RoomBookingID IS NULL)
        OR
        (AppointmentID IS NULL AND RoomBookingID IS NOT NULL)
    ),
    CONSTRAINT fk_payment_appointment FOREIGN KEY (AppointmentID)
        REFERENCES Appointment(AppointmentID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_payment_booking FOREIGN KEY (RoomBookingID)
        REFERENCES Room_Booking(RoomBookingID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- SAMPLE DATA
-- (inserted BEFORE the triggers are created so the load is never blocked)
-- ---------------------------------------------------------------------
INSERT INTO Patient
 (PatientID,FirstName,LastName,DateOfBirth,Gender,HouseStreet,City,State,PINCode)
VALUES
 (1,'Aarav','Sharma','2001-04-12','Male','Sector 15','Chandigarh','Chandigarh','160015'),
 (2,'Meera','Kaur','1998-09-23','Female','Phase 7','Mohali','Punjab','160062');

INSERT INTO Patient_Contact (PatientID,ContactNumber) VALUES
 (1,'9876543210'),(1,'9876543211'),(2,'9876543222');

INSERT INTO Department (DepartmentID,DepartmentName,Description) VALUES
 (1,'Cardiology','Heart and cardiovascular care'),
 (2,'Orthopedics','Bone and joint care');

INSERT INTO Doctor
 (DoctorID,FirstName,LastName,Qualification,ExperienceYears,Specialization,
  ConsultationFee,ContactNumber,Email)
VALUES
 (1,'Rohan','Mehta','MBBS, MD',12,'Cardiology',800.00,'9876500001','rohan.mehta@example.com'),
 (2,'Simran','Gill','MBBS, MS',8,'Orthopedics',700.00,'9876500002','simran.gill@example.com');

INSERT INTO Doctor_Department (DoctorID,DepartmentID,AssignmentDate) VALUES
 (1,1,'2024-01-10'),(2,2,'2023-06-01');

INSERT INTO Appointment
 (AppointmentID,PatientID,DoctorID,AppointmentDate,AppointmentTime,ReasonForVisit)
VALUES
 (1,1,1,'2026-11-15','10:30:00','Routine heart consultation'),
 (2,2,2,'2026-11-16','11:00:00','Knee pain');

INSERT INTO Room_Type (RoomTypeID,TypeName,Description,StandardDailyRate,Capacity) VALUES
 (1,'General','Shared general ward',1500.00,3),
 (2,'Private','Single occupancy room',3500.00,1);

INSERT INTO Room (RoomID,RoomTypeID,RoomNumber,FloorNumber) VALUES
 (1,1,'G-101',1),(2,2,'P-201',2);

-- Booking 1 is Confirmed; booking 2 is Requested so ConfirmRoomBooking(2) can be demonstrated
INSERT INTO Room_Booking
 (RoomBookingID,PatientID,RoomID,AdmissionDate,ExpectedDays,BookingStatus)
VALUES
 (1,1,1,'2026-11-18',3,'Confirmed'),
 (2,2,2,'2026-11-20',2,'Requested');

INSERT INTO Admission
 (AdmissionID,RoomBookingID,AdmissionDate,ExpectedDischargeDate,AdmissionStatus)
VALUES
 (1,1,'2026-11-18','2026-11-21','Admitted');

INSERT INTO Payment
 (PaymentID,AppointmentID,RoomBookingID,Amount,PaymentMethod,PaymentStatus,TransactionReference)
VALUES
 (1,1,NULL,800.00,'UPI','Paid','TXN-APPT-001'),
 (2,NULL,1,4500.00,'Card','Paid','TXN-ROOM-001');

-- ---------------------------------------------------------------------
-- PHASE 4: STORED PROGRAMS
-- ---------------------------------------------------------------------
DELIMITER $$

-- Cursor Program 1 -----------------------------------------------------
CREATE PROCEDURE AppointmentStatusReport()
BEGIN
    DECLARE v_done    INT DEFAULT 0;
    DECLARE v_id      INT;
    DECLARE v_patient VARCHAR(170);
    DECLARE v_date    DATE;
    DECLARE v_time    TIME;
    DECLARE v_status  VARCHAR(20);
    DECLARE v_total   INT DEFAULT 0;

    DECLARE appointment_cursor CURSOR FOR
        SELECT a.AppointmentID,
               CONCAT(p.FirstName, ' ', p.LastName),
               a.AppointmentDate, a.AppointmentTime,
               a.AppointmentStatus
        FROM Appointment a
        JOIN Patient p ON p.PatientID = a.PatientID
        ORDER BY a.AppointmentDate, a.AppointmentTime;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DROP TEMPORARY TABLE IF EXISTS Appointment_Report;
    CREATE TEMPORARY TABLE Appointment_Report (
        AppointmentID     INT,
        PatientName       VARCHAR(170),
        AppointmentDate   DATE,
        AppointmentTime   TIME,
        AppointmentStatus VARCHAR(20)
    );

    OPEN appointment_cursor;
    read_loop: LOOP
        FETCH appointment_cursor INTO v_id, v_patient, v_date, v_time, v_status;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;
        INSERT INTO Appointment_Report
        VALUES (v_id, v_patient, v_date, v_time, v_status);
        SET v_total = v_total + 1;
    END LOOP;
    CLOSE appointment_cursor;

    SELECT * FROM Appointment_Report;
    SELECT v_total AS Total_Appointments;
END$$

-- Cursor Program 2 -----------------------------------------------------
CREATE PROCEDURE RoomBookingChargeSummary()
BEGIN
    DECLARE v_done         INT DEFAULT 0;
    DECLARE v_booking_id   INT;
    DECLARE v_patient_name VARCHAR(170);
    DECLARE v_room_no      VARCHAR(20);
    DECLARE v_rate         DECIMAL(10,2);
    DECLARE v_days         INT;
    DECLARE v_total        DECIMAL(12,2);

    DECLARE booking_cursor CURSOR FOR
        SELECT rb.RoomBookingID,
               CONCAT(p.FirstName, ' ', p.LastName),
               r.RoomNumber, rt.StandardDailyRate,
               rb.ExpectedDays
        FROM Room_Booking rb
        JOIN Patient   p  ON p.PatientID   = rb.PatientID
        JOIN Room      r  ON r.RoomID      = rb.RoomID
        JOIN Room_Type rt ON rt.RoomTypeID = r.RoomTypeID
        WHERE rb.BookingStatus IN ('Requested','Confirmed')
        ORDER BY rb.RoomBookingID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DROP TEMPORARY TABLE IF EXISTS Room_Charge_Report;
    CREATE TEMPORARY TABLE Room_Charge_Report (
        RoomBookingID   INT,
        PatientName     VARCHAR(170),
        RoomNumber      VARCHAR(20),
        DailyRate       DECIMAL(10,2),
        ExpectedDays    INT,
        EstimatedCharge DECIMAL(12,2)
    );

    OPEN booking_cursor;
    booking_loop: LOOP
        FETCH booking_cursor
        INTO v_booking_id, v_patient_name, v_room_no, v_rate, v_days;
        IF v_done = 1 THEN
            LEAVE booking_loop;
        END IF;
        SET v_total = v_rate * v_days;
        INSERT INTO Room_Charge_Report
        VALUES (v_booking_id, v_patient_name, v_room_no, v_rate, v_days, v_total);
    END LOOP;
    CLOSE booking_cursor;

    SELECT * FROM Room_Charge_Report;
    SELECT COALESCE(SUM(EstimatedCharge), 0) AS Total_Estimated_Charges
    FROM Room_Charge_Report;
END$$

-- Stored Procedure 1 ---------------------------------------------------
CREATE PROCEDURE BookPatientAppointment(
    IN  p_patient_id        INT,
    IN  p_doctor_id         INT,
    IN  p_date              DATE,
    IN  p_time              TIME,
    IN  p_reason            VARCHAR(255),
    OUT p_new_appointment_id INT
)
BEGIN
    DECLARE v_patient_count INT DEFAULT 0;
    DECLARE v_doctor_count  INT DEFAULT 0;
    DECLARE v_overlap_count INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        SET p_new_appointment_id = NULL;
        RESIGNAL;
    END;

    SET p_new_appointment_id = NULL;

    IF p_date IS NULL OR p_time IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Appointment date and time are required';
    END IF;

    SELECT COUNT(*) INTO v_patient_count
    FROM Patient
    WHERE PatientID = p_patient_id AND PatientStatus = 'Active';
    IF v_patient_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Patient does not exist or is inactive';
    END IF;

    SELECT COUNT(*) INTO v_doctor_count
    FROM Doctor
    WHERE DoctorID = p_doctor_id AND DoctorStatus = 'Active';
    IF v_doctor_count = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Doctor does not exist or is inactive';
    END IF;

    SELECT COUNT(*) INTO v_overlap_count
    FROM Appointment
    WHERE DoctorID = p_doctor_id
      AND AppointmentDate = p_date
      AND AppointmentTime = p_time
      AND AppointmentStatus = 'Scheduled';
    IF v_overlap_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Doctor already has an appointment at this time';
    END IF;

    INSERT INTO Appointment
        (PatientID, DoctorID, AppointmentDate, AppointmentTime,
         ReasonForVisit, AppointmentStatus)
    VALUES
        (p_patient_id, p_doctor_id, p_date, p_time, p_reason, 'Scheduled');

    SET p_new_appointment_id = LAST_INSERT_ID();
END$$

-- Stored Procedure 2 ---------------------------------------------------
CREATE PROCEDURE ConfirmRoomBooking(
    IN  p_booking_id INT,
    OUT p_result     VARCHAR(100)
)
BEGIN
    DECLARE v_room_id        INT DEFAULT NULL;
    DECLARE v_booking_status VARCHAR(20) DEFAULT NULL;
    DECLARE v_room_status    VARCHAR(20) DEFAULT NULL;

    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        ROLLBACK;
        SET p_result = 'Booking or room record was not found';
    END;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_result = 'Confirmation failed; transaction rolled back';
        RESIGNAL;
    END;

    SET p_result = 'Confirmation started';
    START TRANSACTION;

    SELECT rb.RoomID, rb.BookingStatus, r.RoomStatus
    INTO v_room_id, v_booking_status, v_room_status
    FROM Room_Booking rb
    JOIN Room r ON r.RoomID = rb.RoomID
    WHERE rb.RoomBookingID = p_booking_id
    FOR UPDATE;

    IF v_booking_status <> 'Requested' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only requested bookings can be confirmed';
    END IF;

    IF v_room_status = 'Maintenance' OR v_room_status = 'Occupied' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Room is not available for confirmation';
    END IF;

    UPDATE Room_Booking SET BookingStatus = 'Confirmed'
    WHERE RoomBookingID = p_booking_id;

    UPDATE Room SET RoomStatus = 'Reserved'
    WHERE RoomID = v_room_id;

    COMMIT;
    SET p_result = 'Booking confirmed and room reserved';
END$$

-- Function 1 -----------------------------------------------------------
CREATE FUNCTION CalculateRoomCharge(p_booking_id INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_rate DECIMAL(10,2) DEFAULT NULL;
    DECLARE v_days INT DEFAULT NULL;

    DECLARE EXIT HANDLER FOR NOT FOUND
        RETURN NULL;

    IF p_booking_id IS NULL OR p_booking_id <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A valid room booking ID is required';
    END IF;

    SELECT rt.StandardDailyRate, rb.ExpectedDays
    INTO v_rate, v_days
    FROM Room_Booking rb
    JOIN Room r       ON r.RoomID      = rb.RoomID
    JOIN Room_Type rt ON rt.RoomTypeID = r.RoomTypeID
    WHERE rb.RoomBookingID = p_booking_id;

    RETURN v_rate * v_days;
END$$

-- Function 2 -----------------------------------------------------------
CREATE FUNCTION GetDoctorAppointmentCount(p_doctor_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_count         INT DEFAULT 0;
    DECLARE v_doctor_exists INT DEFAULT 0;

    IF p_doctor_id IS NULL OR p_doctor_id <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A valid doctor ID is required';
    END IF;

    SELECT COUNT(*) INTO v_doctor_exists
    FROM Doctor WHERE DoctorID = p_doctor_id;
    IF v_doctor_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Doctor ID does not exist';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM Appointment
    WHERE DoctorID = p_doctor_id AND AppointmentStatus = 'Scheduled';

    RETURN v_count;
END$$

-- Trigger 1 ------------------------------------------------------------
CREATE TRIGGER BeforeAppointmentInsert
BEFORE INSERT ON Appointment
FOR EACH ROW
BEGIN
    DECLARE v_doctor_status VARCHAR(20);
    DECLARE v_conflicts     INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Doctor ID does not exist';
    END;

    SELECT DoctorStatus INTO v_doctor_status
    FROM Doctor WHERE DoctorID = NEW.DoctorID;

    IF v_doctor_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Appointment cannot be assigned to an inactive doctor';
    END IF;

    SELECT COUNT(*) INTO v_conflicts
    FROM Appointment
    WHERE DoctorID = NEW.DoctorID
      AND AppointmentDate = NEW.AppointmentDate
      AND AppointmentTime = NEW.AppointmentTime
      AND AppointmentStatus = 'Scheduled';

    IF v_conflicts > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Doctor already has a scheduled appointment at this time';
    END IF;
END$$

-- Trigger 2 ------------------------------------------------------------
CREATE TRIGGER BeforeRoomBookingInsert
BEFORE INSERT ON Room_Booking
FOR EACH ROW
BEGIN
    DECLARE v_room_status VARCHAR(20);
    DECLARE v_conflicts   INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Selected room does not exist';
    END;

    IF NEW.ExpectedDays <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Expected stay must be greater than zero';
    END IF;

    SELECT RoomStatus INTO v_room_status
    FROM Room WHERE RoomID = NEW.RoomID;

    IF v_room_status IN ('Maintenance','Occupied') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Selected room is not available';
    END IF;

    SELECT COUNT(*) INTO v_conflicts
    FROM Room_Booking rb
    WHERE rb.RoomID = NEW.RoomID
      AND rb.BookingStatus IN ('Requested','Confirmed')
      AND NEW.AdmissionDate < DATE_ADD(rb.AdmissionDate, INTERVAL rb.ExpectedDays DAY)
      AND rb.AdmissionDate  < DATE_ADD(NEW.AdmissionDate, INTERVAL NEW.ExpectedDays DAY);

    IF v_conflicts > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Room already has an overlapping active booking';
    END IF;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------
-- VERIFICATION
-- ---------------------------------------------------------------------
SHOW TABLES;                          -- expect 11 tables

SELECT * FROM Patient;
SELECT * FROM Patient_Contact;
SELECT * FROM Department;
SELECT * FROM Doctor;
SELECT * FROM Doctor_Department;
SELECT * FROM Appointment;
SELECT * FROM Room_Type;
SELECT * FROM Room;
SELECT * FROM Room_Booking;
SELECT * FROM Admission;
SELECT * FROM Payment;

-- JOIN 1: appointments with patient and doctor
SELECT a.AppointmentID, p.FirstName, p.LastName,
       CONCAT(d.FirstName,' ',d.LastName) AS DoctorName,
       a.AppointmentDate, a.AppointmentTime, a.AppointmentStatus
FROM Appointment a
JOIN Patient p ON a.PatientID = p.PatientID
JOIN Doctor  d ON a.DoctorID  = d.DoctorID
ORDER BY a.AppointmentID;

-- JOIN 2: room bookings with patient, room and room type
SELECT rb.RoomBookingID, CONCAT(p.FirstName,' ',p.LastName) AS PatientName,
       r.RoomNumber, rt.TypeName AS RoomType, rt.StandardDailyRate,
       rb.AdmissionDate, rb.ExpectedDays, rb.BookingStatus
FROM Room_Booking rb
JOIN Patient   p  ON rb.PatientID = p.PatientID
JOIN Room      r  ON rb.RoomID    = r.RoomID
JOIN Room_Type rt ON r.RoomTypeID = rt.RoomTypeID
ORDER BY rb.RoomBookingID;

-- JOIN 3: doctor-department assignments
SELECT CONCAT(d.FirstName,' ',d.LastName) AS DoctorName,
       dep.DepartmentName, dd.AssignmentDate, dd.AssignmentStatus
FROM Doctor_Department dd
JOIN Doctor d        ON dd.DoctorID     = d.DoctorID
JOIN Department dep  ON dd.DepartmentID = dep.DepartmentID
ORDER BY d.DoctorID, dep.DepartmentID;

-- JOIN 4: payments and their source
SELECT PaymentID, Amount, PaymentMethod, PaymentStatus, AppointmentID, RoomBookingID
FROM Payment ORDER BY PaymentID;

-- JOIN 5: admissions linked to bookings
SELECT ad.AdmissionID, ad.RoomBookingID, ad.AdmissionDate,
       ad.ExpectedDischargeDate, ad.AdmissionStatus,
       rb.PatientID, rb.RoomID, rb.BookingStatus
FROM Admission ad
JOIN Room_Booking rb ON ad.RoomBookingID = rb.RoomBookingID
ORDER BY ad.AdmissionID;

-- ---------------------------------------------------------------------
-- DEMONSTRATION OF STORED PROGRAMS
-- ---------------------------------------------------------------------
CALL AppointmentStatusReport();       -- 2 rows
CALL RoomBookingChargeSummary();      -- 4500.00 + 7000.00 = 11500.00

CALL BookPatientAppointment(1, 1, '2026-12-15', '12:00:00',
                            'Follow-up consultation', @new_appointment_id);
SELECT @new_appointment_id AS New_Appointment_ID;

CALL ConfirmRoomBooking(2, @confirmation_result);
SELECT @confirmation_result AS Result;

SELECT CalculateRoomCharge(1)        AS Estimated_Room_Charge;     -- 4500.00
SELECT GetDoctorAppointmentCount(1)  AS Scheduled_Appointments;    -- 2 after the demo booking

-- ---------------------------------------------------------------------
-- NEGATIVE TESTS (uncomment and run ONE at a time; each must fail)
-- ---------------------------------------------------------------------
-- Duplicate department name:
-- INSERT INTO Department(DepartmentName) VALUES ('Cardiology');
-- Invalid patient FK:
-- INSERT INTO Appointment(PatientID,DoctorID,AppointmentDate,AppointmentTime)
--   VALUES (999,1,'2026-11-18','09:00:00');
-- Trigger 1: double-booked doctor slot:
-- INSERT INTO Appointment(PatientID,DoctorID,AppointmentDate,AppointmentTime)
--   VALUES (2,1,'2026-11-15','10:30:00');
-- Trigger 2: overlapping room booking:
-- INSERT INTO Room_Booking(PatientID,RoomID,AdmissionDate,ExpectedDays)
--   VALUES (2,1,'2026-11-19',2);
-- Payment with no source:
-- INSERT INTO Payment(AppointmentID,RoomBookingID,Amount,PaymentMethod)
--   VALUES (NULL,NULL,100,'Cash');
-- Payment with both sources:
-- INSERT INTO Payment(AppointmentID,RoomBookingID,Amount,PaymentMethod)
--   VALUES (2,2,100,'Cash');
-- Negative amount:
-- INSERT INTO Payment(AppointmentID,Amount,PaymentMethod)
--   VALUES (2,-100,'Cash');
