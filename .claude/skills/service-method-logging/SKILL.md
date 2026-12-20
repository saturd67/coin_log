---
name: service-method-logging
description: Enforces the application logging pattern for Java service implementations - a private static slf4j LOGGER, a LOGGER.info line with the inputs at the start of every main (interface-declared) service method, a LOGGER.info line with the result when the method saves something, and a LOGGER.warn with the failing ID before a lookup check throws. Use when creating, modifying, or reviewing service methods in CMMS_API (service/**/impl).
---

# Service Method Logging Convention

## Objective

Every main service method writes to the application log when it starts, so the log shows what each request asked for, what it saved, and which ID a check rejected.

The log is the project's logback setup (`CMMS_API/src/main/resources/logback-spring.xml`): INFO and above go to the console and to `temp/log/application.log`.

BaseController answers a thrown exception with `printStackTrace()` only, which reaches the console but not `application.log`. The service log lines are what make a request traceable in the file.

## 1. Logger Declaration

Use slf4j, declared the same way as the rest of the project (the task executors, `MailSender`):

```java
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;

@Service("workOrderEmergencyService")
@Transactional(readOnly = true)
public class WorkOrderEmergencyServiceImpl implements WorkOrderEmergencyService {

	private static Logger LOGGER = LoggerFactory.getLogger(WorkOrderEmergencyServiceImpl.class);

	@Autowired
	private WorkOrderDao workOrderDao;
```

Rules:
- Field: `private static Logger LOGGER`, the first field of the class, before the `@Autowired` fields.
- `LoggerFactory.getLogger(<the class itself>.class)`.
- Imports `org.slf4j.Logger` and `org.slf4j.LoggerFactory`, before the `org.springframework` imports.

## 2. Start Log: The First Line of Every Main Method

A main method is a public method declared by the service interface. Its first statement is a `LOGGER.info` with the action and its inputs, followed by a blank line:

```java
@Override
@Transactional(readOnly = false, rollbackFor = Exception.class)
public WorkOrder submit(RequestWorkOrderModel requestWorkOrderModel, User user) throws Exception {
	LOGGER.info("submit emergency work order - user: " + user.getIdentifier() + ", request: " + requestWorkOrderModel);

	// everything is checked before anything is saved
	String name = requiredText(requestWorkOrderModel.getName(), "Enter the work order name.");
	...
}
```

```java
public WorkOrderActivity save(WorkOrder workOrder, WorkOrderStatus fromWorkOrderStatus, WorkOrderStatus toWorkOrderStatus, String remark) throws Exception {
	LOGGER.info("save work order activity - work order: " + workOrder.getIdentifier() + ", from: " + fromWorkOrderStatus + ", to: " + toWorkOrderStatus + ", remark: " + remark);

	WorkOrderActivity workOrderActivity = new WorkOrderActivity();
	...
}
```

Private helper methods (e.g. `findPicUser`, `findAssets`, `requiredText`) do not get a start log.

## 3. Result Log: What the Method Saved

When the method saves or changes something, log the result just before returning: the identifier, and the reference number when there is one.

```java
	LOGGER.info("emergency work order submitted - identifier: " + savedWorkOrder.getIdentifier() + ", reference number: " + savedWorkOrder.getReferenceNumber());
	return savedWorkOrder;
```

```java
	WorkOrderActivity savedWorkOrderActivity = this.workOrderActivityDao.save(workOrderActivity);

	LOGGER.info("work order activity saved - identifier: " + savedWorkOrderActivity.getIdentifier());
	return savedWorkOrderActivity;
```

Do not repeat the inputs that the start log already shows.

## 4. Rejected Lookups: WARN Before the Throw

When a lookup check fails, log a WARN with the ID that failed, then throw the exception with the message for the user. The log carries the detail; the user's message stays plain.

```java
if (picUser == null || Boolean.TRUE.equals(picUser.getIsClosed())) {
	LOGGER.warn("NTT PIC not found or closed - picUserId: " + picUserId);
	throw new Exception("Select an NTT PIC.");
}
```

```java
if (asset == null || Boolean.TRUE.equals(asset.getIsClosed())) {
	LOGGER.warn("asset not found or closed - assetId: " + assetId);
	throw new Exception("Asset not found.");
}
```

A check on a value the start log already shows (an empty name, no asset picked) needs no WARN.

Do not wrap a method in try/catch to log and rethrow. BaseController answers the exception: NotFoundException -> onNotFound, AccessDeniedException -> onAccessDenied, any other exception -> onException.

## 5. Message Format

```text
<action, lower case> - <name>: <value>, <name>: <value>
```

- The action says what the method does, in lower case: `submit emergency work order`, `save work order activity`. The result log uses the past tense: `emergency work order submitted`, `work order activity saved`.
- Then ` - ` and the values as `name: value` pairs separated by `, `.
- Build the message with string concatenation, as the rest of the project does.
- A request model is logged whole: its `toString()` writes its fields as JSON.
- An enum is logged as itself: its `toString()` gives its name (e.g. `Submitted`); `null` prints as `null`.

**Preferred:**

```java
LOGGER.info("submit emergency work order - user: " + user.getIdentifier() + ", request: " + requestWorkOrderModel);
LOGGER.warn("asset not found or closed - assetId: " + assetId);
```

**Avoid:**

```java
LOGGER.info("submit");                                  // no inputs
LOGGER.info("user: " + user);                           // the User object (it holds the password)
LOGGER.info("saved " + savedWorkOrder);                 // the whole entity instead of its identifier
System.out.println("submit emergency work order");      // not the application log
```

## 6. What Not to Log

- Never log a `User` object, or any object that holds a password or token. Log `user.getIdentifier()`.
- Log an entity by its identifier (and reference number), not the whole object.
- A request model that carries a password or token (e.g. a login or user request) is not logged whole: log its other fields one by one.

## 7. Scope

This convention covers service implementation classes (`CMMS_API/src/main/java/com/secure365/cmms/service/**/impl/`), for every service method created or changed. It does not cover controllers, DAOs or objects.

Services written before this convention have no logging. Do not add logging to them in passing while working on something else; add it when asked to.

## 8. Important Restrictions

- Do not change the declaration to `static final`, `log`, `logger` or a Lombok annotation: keep `private static Logger LOGGER`.
- Do not use `System.out.println` or `printStackTrace()` for service logging.
- Do not leave a main method without its start log.
- Do not log passwords, tokens or `User` objects (section 6).
- Do not add a try/catch only to log (section 4).

## 9. Final Expected Behavior

Whenever generating or modifying a service implementation method, Claude Code MUST:

1. Declare `private static Logger LOGGER = LoggerFactory.getLogger(<Class>.class);` in the class if it is not there.
2. Start every main method with `LOGGER.info("<action> - <inputs>");`.
3. End a method that saves or changes something with `LOGGER.info("<result> - identifier: ...");`.
4. Log `LOGGER.warn("<what> not found or closed - <id name>: " + id);` before throwing on a failed lookup.

**Final rule:**

A service method's first line tells the log what it was asked to do, its last line what it saved, and a rejected lookup which ID was rejected.
