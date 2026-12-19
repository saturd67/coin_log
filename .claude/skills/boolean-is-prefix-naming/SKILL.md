---
name: boolean-is-prefix-naming
description: Enforces the boolean naming convention that every boolean variable starts with "is" (isLoading, isRequired, isDialogVisible). Covers Java locals, parameters and object fields (Boolean isXxx with getIsXxx/setIsXxx, column IS_XXX, JSON key "isXxx") and Vue/TypeScript data, refs, props and computed values. Use when creating, modifying, reviewing, or refactoring any variable that holds a boolean.
---

# Boolean "is" Prefix Naming Convention

## Objective

Every variable that holds a boolean value MUST start with `is`.

A reader should know a variable is a true/false flag, and what it means when true, from its name alone.

**Primary principle:**

```text
is[Condition]
```

`Condition` describes what is true when the value is `true`, in camelCase, written in the positive form.

## 1. Standard Naming Rules

**Preferred:**

```java
boolean isVendor = user.getVendor() != null;
Boolean isAuthorized = authorizationManager.check(user, permission);
Boolean isChanged = !oldRecord.equals(newRecord);
```

```ts
const isLoading = ref(false);
const isPageLoading = ref(true);
const isDialogVisible = ref(false);
```

**Avoid:**

```java
Boolean checkStatus = ...;
Boolean filterStatus = ...;
Boolean status = ...;
boolean exclude = ...;
boolean valid = ...;
boolean flag = ...;
```

```ts
const loading = ref(false);
const showDialog = ref(false);
const display = ref(false);
const passwordNotMatch = ref(false);
```

Do not use generic names for booleans such as:
- status
- flag
- check / checkStatus
- result
- valid
- done
- success
- error

Rewrite them as `is` + what the value actually means: `isApproved`, `isValid`, `isDone`, `isSuccessful`, `isFailed`.

## 2. Turning Other Prefixes into "is"

Booleans that would naturally start with `has`, `can`, `should`, `show`, `need`, `allow` or a bare verb must be rephrased so they start with `is`.

| Instead of | Use |
|---|---|
| `hasPermission` | `isPermitted` |
| `hasChildren` | `isParent` or `isChildrenPresent` |
| `hasError` | `isErrorPresent` or `isFailed` |
| `canEdit` | `isEditable` |
| `canDelete` | `isDeletable` |
| `shouldRefresh` | `isRefreshRequired` |
| `needApproval` | `isApprovalRequired` |
| `allowUpload` | `isUploadAllowed` |
| `showDialog` | `isDialogVisible` |
| `display` / `visible` | `isVisible` (or `is[Thing]Visible`) |
| `exclude` | `isExcluded` |
| `checkStatus` | `is[WhatWasChecked]`, e.g. `isActive`, `isClosed` |
| `filterStatus` | `is[WhatIsFiltered]`, e.g. `isFiltered`, `isFilterApplied` |
| `rememberMe` | `isRememberMe` |
| `passwordNotMatch` | `isPasswordMismatched` |

Pick the wording that reads naturally in an `if` statement:

```java
if (isApprovalRequired) { ... }
```

```ts
if (isDialogVisible.value) { ... }
```

## 3. Positive Form Only

Name the boolean after the positive condition. Express the negative with `!` at the point of use.

**Preferred:**

```java
boolean isValid = validate(record);
if (!isValid) { ... }
```

**Avoid:**

```java
boolean isNotValid = !validate(record);
boolean isNotDeleted = ...;
```

Use a real opposite word when one exists and is the natural meaning of the flag: `isInvalid`, `isDisabled`, `isIncomplete`, `isInactive`. Never use `isNot...`.

## 4. Combining with Object-Based Naming

When the condition is about a specific object, include the object name after `is`, so the boolean still says which object it describes. This follows the same idea as the `object-based-variable-naming` skill.

```java
boolean isWorkOrderClosed = workOrder.getStatus() == WorkOrderStatus.CLOSED;
boolean isContactMember = contactIds.contains(user.getIdentifier());
boolean isTeamMember = teamIds.contains(user.getIdentifier());
```

```ts
const isAssetTypeLoading = ref(false);
const isLocationLoading = ref(false);
const isExportReportLoading = ref(false);
```

When several booleans describe the same state for different objects, the object name is what tells them apart: `isAccountLoading`, `isContactLoading`, `isHistoryLoading`.

## 5. Java Object Fields (JPA + toJsonMap)

Object classes in `CMMS_API/src/main/java/com/secure365/cmms/object/` already follow one pattern. New boolean fields MUST use it exactly:

```java
private Boolean isRequired;

@Column(name = "IS_REQUIRED", nullable = false)
public Boolean getIsRequired() {
	return isRequired;
}

public void setIsRequired(Boolean isRequired) {
	this.isRequired = isRequired;
}
```

```java
linkedHashMap.putIfAbsent("isRequired", isRequired);
```

```sql
IS_REQUIRED BOOLEAN
```

Rules:
- Field: `Boolean isXxx` (wrapper type, matching the existing objects).
- Getter: `getIsXxx()`. Setter: `setIsXxx(...)`.
- Column: `IS_XXX`.
- JSON key in `toJsonMap()`: `"isXxx"`, the same as the field name.

**Never** write the getter as `isXxx()` for a field named `isXxx`:

```java
// WRONG
private boolean isRequired;
public boolean isRequired() { return isRequired; }
```

The objects use property access (`@Column` sits on the getter), so JPA derives the property name from the getter. `isRequired()` makes the property `required`, not `isRequired`, which breaks HQL that refers to `isRequired` and no longer matches the `"isRequired"` key the frontend reads.

## 6. Vue / TypeScript

Apply the rule to everything the project names itself:

- `ref()` / `reactive()` values
- `data()` properties
- `computed` values that return a boolean
- Props declared by our own components (`isVisible: boolean`, `isPageChanged?: boolean`)
- Fields in our own TypeScript interfaces and types

```ts
const isTableLoading = ref(false);
const isToolbarCollapsed = ref(false);

const isSubmitDisabled = computed(() => isLoading.value || v$.value.$invalid);
```

```ts
defineProps<{
  isVisible: boolean;
  isPageChanged?: boolean;
}>();
```

In templates, our own props are written in kebab case as usual: `:is-visible="isDialogVisible"`.

## 7. Names Owned by Someone Else: Do Not Rename

The rule applies to names we choose. Keys and props defined by a library, framework or external contract keep their own names. Bind them to an `is` variable instead.

Do not rename:
- Vue watcher options: `immediate`, `deep`
- vue-router route meta read by our guards and the router: `requiresAuth`
- Vuelidate rules: `required`
- PrimeVue component props: `visible`, `disabled`, `loading`, `selectable`, `collapsible`, etc.
- Chart.js options: `maintainAspectRatio`, `usePointStyle`, `fill`, `display`
- html2canvas / html2pdf options: `useCORS`
- Any JSON field, DB column or API parameter owned by another system

**Correct, a PrimeVue prop bound to our own `is` variable:**

```vue
<Dialog v-model:visible="isDialogVisible" />
<Button :loading="isExportReportLoading" :disabled="isSubmitDisabled" />
```

## 8. Existing Names That Cross a Boundary

Some existing booleans are part of a contract between layers: a Java object field, its `@Column`, its `toJsonMap()` key, and the frontend code that reads that key (for example `User.rememberMe`).

- Do not rename such a field in passing while working on something else.
- Rename it only when asked to, and then rename every layer together: field, getter, setter, `@Column`, the SQL column in `create-tables_mysql.sql`, the `toJsonMap()` key, any HQL that names the property, and every frontend reference.
- Local variables, method parameters and component-local state have no such contract. Rename them freely when touching that code.

## 9. Scope

This convention covers **variables**: local variables, method parameters, class fields, Vue state, props and computed values.

It does not cover method names. Leave methods such as `checkStatus()` as they are unless asked to rename them.

## 10. Important Restrictions

- Do not change a variable's type (`Boolean` vs `boolean`, `Ref<boolean>`) to satisfy this rule.
- Do not create double prefixes such as `isIsActive` or `isHasPermission`.
- Do not use `isNot...` names.
- Do not rename library-owned keys or props (section 7).
- Do not rename cross-layer fields without renaming every layer (section 8).
- Do not sacrifice meaning for the prefix: `isFlag`, `isStatus` and `isCheck` are as unclear as `flag`, `status` and `check`.

## 11. Final Expected Behavior

Whenever generating or modifying code, Claude Code MUST name every new boolean variable with an `is` prefix, and rename unclear boolean locals in the code it touches.

**Java:**

```java
boolean isVendor = user.getVendor() != null;
Boolean isApprovalRequired = scheduler.getIsRequiredCustomerApprove();
boolean isWorkOrderClosed = workOrder.getStatus() == WorkOrderStatus.CLOSED;

if (isVendor && !isWorkOrderClosed) { ... }
```

**Vue / TypeScript:**

```ts
const isLoading = ref(false);
const isDialogVisible = ref(false);
const isSubmitDisabled = computed(() => isLoading.value);
```

```vue
<Dialog v-model:visible="isDialogVisible" />
```

**Final rule:**

A boolean variable's name starts with `is`, is followed by the positive condition it represents, and reads as a yes/no question: "is the dialog visible?" → `isDialogVisible`.
