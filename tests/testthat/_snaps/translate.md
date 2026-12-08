# call with named argument

    Code
      rel_translate(quo(c(1, b = 2)))
    Condition
      Error:
      ! Can't translate function `c()`.
      i If DuckDB has an equivalent function, call it with the `dd$` escape hatch, e.g. `dd$fun(...)`; see `vignette("duckdb")`.

# a %in% b

    Code
      rel_translate(quo(a %in% b), data.frame(a = 1:3, b = 2:4))
    Condition
      Error:
      ! Can't access data in this context

# %in% translates to IN for comparable classes

    Code
      rel_translate(quo(a %in% as.character(1:101)), df)
    Condition
      Error:
      ! Can't translate `%in%` with more than 100 values of a class that differs from the left-hand side.

# %in% translates to IN only up to the maximum number of values

    Code
      rel_translate(quo(a %in% above_max), df)
    Condition
      Error:
      ! Can't translate `%in%` with more than 1000 values.

# %in% with NaN in the values falls back

    Code
      rel_translate(quo(a %in% NaN), df)
    Condition
      Error:
      ! Can't translate `%in%` with `NaN` in the values.
    Code
      rel_translate(quo(a %in% c(1, NaN)), df)
    Condition
      Error:
      ! Can't translate `%in%` with `NaN` in the values.
    Code
      rel_translate(quo((a + 1) %in% c(1, NA, NaN)), df)
    Condition
      Error:
      ! Can't translate `%in%` with `NaN` in the values.

# %in% translates to IN only for known classes

    Code
      rel_translate(quo(d %in% hours), data)
    Condition
      Error:
      ! Can't translate `%in%` with <difftime> values.

# comparison expression translated

    Code
      rel_translate(quo(a > 123L), df)
    Output
      List of 2
       $ cmp_op: chr ">"
       $ exprs :List of 2
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ :List of 2
        .. ..$ val  : int 123
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_constant" "relational_relexpr"
       - attr(*, "class")= chr [1:2] "relational_relexpr_comparison" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(quo(a > 123), df)
    Output
      List of 2
       $ cmp_op: chr ">"
       $ exprs :List of 2
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ :List of 2
        .. ..$ val  : num 123
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_constant" "relational_relexpr"
       - attr(*, "class")= chr [1:2] "relational_relexpr_comparison" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(quo(a == b), df)
    Output
      List of 2
       $ cmp_op: chr "=="
       $ exprs :List of 2
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ :List of 3
        .. ..$ name : chr "b"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       - attr(*, "class")= chr [1:2] "relational_relexpr_comparison" "relational_relexpr"
       - attr(*, "used")= chr [1:2] "a" "b"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(quo(a <= c), df)
    Output
      List of 2
       $ cmp_op: chr "<="
       $ exprs :List of 2
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ :List of 3
        .. ..$ name : chr "c"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       - attr(*, "class")= chr [1:2] "relational_relexpr_comparison" "relational_relexpr"
       - attr(*, "used")= chr [1:2] "a" "c"
       - attr(*, "has_window")= logi FALSE

# aggregation primitives

    Code
      rel_translate(expr(sum(a)), df)
    Output
      List of 4
       $ name     : chr "___sum_na"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(sum(a, b)), df)
    Condition
      Error:
      ! `sum()` needs exactly one argument besides the optional `na.rm`

---

    Code
      rel_translate(expr(sum(a, na.rm = TRUE)), df)
    Output
      List of 4
       $ name     : chr "sum"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(sum(a, na.rm = FALSE)), df)
    Output
      List of 4
       $ name     : chr "___sum_na"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(sum(a, na.rm = b)), df)
    Condition
      Error:
      ! object 'b' not found

---

    Code
      rel_translate(expr(sum(a, na.rm = 1)), df)
    Condition
      Error:
      ! Invalid value for `na.rm` in call to `sum()`

---

    Code
      rel_translate(expr(sum(a)), df, need_window = TRUE)
    Condition
      Error:
      ! `sum(na.rm = FALSE)` not supported in window functions
      i Use `sum(na.rm = TRUE)` after checking for missing values

---

    Code
      rel_translate(expr(min(a)), df)
    Output
      List of 4
       $ name     : chr "___min_na"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(min(a, na.rm = TRUE)), df)
    Output
      List of 4
       $ name     : chr "min"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(max(a)), df)
    Output
      List of 4
       $ name     : chr "___max_na"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(max(a, na.rm = TRUE)), df)
    Output
      List of 4
       $ name     : chr "max"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(any(a)), df)
    Output
      List of 4
       $ name     : chr "___any_na"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(any(a, na.rm = TRUE)), df)
    Output
      List of 4
       $ name     : chr "any"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(all(a)), df)
    Output
      List of 4
       $ name     : chr "___all_na"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(all(a, na.rm = TRUE)), df)
    Output
      List of 4
       $ name     : chr "all"
       $ args     :List of 1
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(mean(a)), df)
    Output
      List of 4
       $ name     : chr "___mean_na"
       $ args     :List of 1
        ..$ x:List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(mean(a, b)), df)
    Condition
      Error:
      ! `mean()` needs exactly one argument besides the optional `na.rm`

---

    Code
      rel_translate(expr(mean(a, na.rm = TRUE)), df)
    Output
      List of 4
       $ name     : chr "mean"
       $ args     :List of 1
        ..$ x:List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(mean(a, na.rm = FALSE)), df)
    Output
      List of 4
       $ name     : chr "___mean_na"
       $ args     :List of 1
        ..$ x:List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(mean(a, na.rm = b)), df)
    Condition
      Error:
      ! object 'b' not found

---

    Code
      rel_translate(expr(mean(a, na.rm = 1)), df)
    Condition
      Error:
      ! Invalid value for `na.rm` in call to `mean()`

---

    Code
      rel_translate(expr(mean(a)), df, need_window = TRUE)
    Condition
      Error:
      ! `mean(na.rm = FALSE)` not supported in window functions
      i Use `mean(na.rm = TRUE)` after checking for missing values

# anyNA() translation

    Code
      # anyNA() as aggregate
      rel_translate(expr(anyNA(a)), df)
    Output
      List of 4
       $ name     : chr "___coalesce"
       $ args     :List of 2
        ..$ :List of 4
        .. ..$ name     : chr "bool_or"
        .. ..$ args     :List of 1
        .. .. ..$ :List of 4
        .. .. .. ..$ name     : chr "is.na"
        .. .. .. ..$ args     :List of 1
        .. .. .. .. ..$ :List of 3
        .. .. .. .. .. ..$ name : chr "a"
        .. .. .. .. .. ..$ rel  : NULL
        .. .. .. .. .. ..$ alias: NULL
        .. .. .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        .. .. .. ..$ order_bys: NULL
        .. .. .. ..$ alias    : NULL
        .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        .. ..$ order_bys: NULL
        .. ..$ alias    : NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        ..$ :List of 2
        .. ..$ val  : logi FALSE
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_constant" "relational_relexpr"
       $ order_bys: NULL
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      # anyNA() as window function with partition
      rel_translate(expr(anyNA(a)), df, need_window = TRUE, partition = "b")
    Output
      List of 6
       $ expr        :List of 4
        ..$ name     : chr "bool_or"
        ..$ args     :List of 1
        .. ..$ :List of 4
        .. .. ..$ name     : chr "is.na"
        .. .. ..$ args     :List of 1
        .. .. .. ..$ :List of 3
        .. .. .. .. ..$ name : chr "a"
        .. .. .. .. ..$ rel  : NULL
        .. .. .. .. ..$ alias: NULL
        .. .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        .. .. ..$ order_bys: NULL
        .. .. ..$ alias    : NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        ..$ order_bys: NULL
        ..$ alias    : NULL
        ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       $ partitions  :List of 1
        ..$ :List of 3
        .. ..$ name : chr "b"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys   : list()
       $ offset_expr : NULL
       $ default_expr: NULL
       $ alias       : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi TRUE

---

    Code
      rel_translate(expr(anyNA(a, recursive = TRUE)), df)
    Condition
      Error:
      ! `anyNA(recursive = )` not supported

---

    Code
      # anyNA() for a double column also checks for NaN
      rel_translate(expr(anyNA(a)), data.frame(a = 1))
    Output
      List of 4
       $ name     : chr "___coalesce"
       $ args     :List of 2
        ..$ :List of 4
        .. ..$ name     : chr "bool_or"
        .. ..$ args     :List of 1
        .. .. ..$ :List of 4
        .. .. .. ..$ name     : chr "|"
        .. .. .. ..$ args     :List of 2
        .. .. .. .. ..$ :List of 4
        .. .. .. .. .. ..$ name     : chr "is.na"
        .. .. .. .. .. ..$ args     :List of 1
        .. .. .. .. .. .. ..$ :List of 3
        .. .. .. .. .. .. .. ..$ name : chr "a"
        .. .. .. .. .. .. .. ..$ rel  : NULL
        .. .. .. .. .. .. .. ..$ alias: NULL
        .. .. .. .. .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        .. .. .. .. .. ..$ order_bys: NULL
        .. .. .. .. .. ..$ alias    : NULL
        .. .. .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        .. .. .. .. ..$ :List of 4
        .. .. .. .. .. ..$ name     : chr "isnan"
        .. .. .. .. .. ..$ args     :List of 1
        .. .. .. .. .. .. ..$ :List of 3
        .. .. .. .. .. .. .. ..$ name : chr "a"
        .. .. .. .. .. .. .. ..$ rel  : NULL
        .. .. .. .. .. .. .. ..$ alias: NULL
        .. .. .. .. .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        .. .. .. .. .. ..$ order_bys: NULL
        .. .. .. .. .. ..$ alias    : NULL
        .. .. .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        .. .. .. ..$ order_bys: NULL
        .. .. .. ..$ alias    : NULL
        .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        .. ..$ order_bys: NULL
        .. ..$ alias    : NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        ..$ :List of 2
        .. ..$ val  : logi FALSE
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_constant" "relational_relexpr"
       $ order_bys: NULL
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi FALSE

---

    Code
      rel_translate(expr(anyNA(a + 1L)), df)
    Condition
      Error:
      ! `anyNA()` can only be translated for a column, not for an expression

---

    Code
      rel_translate(expr(anyNA(a)), data.frame(a = as.difftime(1, units = "secs")))
    Condition
      Error:
      ! `anyNA()` can't be translated for column `a`, its type is not supported

---

    Code
      rel_translate(expr(anyNA()), df)
    Condition
      Error:
      ! `anyNA()` needs exactly one argument

# aggregation primitives with na.rm and window functions

    Code
      # Test aggregation primitives with na.rm = TRUE in window functions
      rel_translate(expr(sum(a, na.rm = TRUE)), df, need_window = TRUE)
    Output
      List of 6
       $ expr        :List of 4
        ..$ name     : chr "sum"
        ..$ args     :List of 1
        .. ..$ :List of 3
        .. .. ..$ name : chr "a"
        .. .. ..$ rel  : NULL
        .. .. ..$ alias: NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ order_bys: NULL
        ..$ alias    : NULL
        ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       $ partitions  : list()
       $ order_bys   : list()
       $ offset_expr : NULL
       $ default_expr: NULL
       $ alias       : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi TRUE

---

    Code
      rel_translate(expr(min(a, na.rm = TRUE)), df, need_window = TRUE)
    Output
      List of 6
       $ expr        :List of 4
        ..$ name     : chr "min"
        ..$ args     :List of 1
        .. ..$ :List of 3
        .. .. ..$ name : chr "a"
        .. .. ..$ rel  : NULL
        .. .. ..$ alias: NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ order_bys: NULL
        ..$ alias    : NULL
        ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       $ partitions  : list()
       $ order_bys   : list()
       $ offset_expr : NULL
       $ default_expr: NULL
       $ alias       : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi TRUE

---

    Code
      rel_translate(expr(max(a, na.rm = TRUE)), df, need_window = TRUE)
    Output
      List of 6
       $ expr        :List of 4
        ..$ name     : chr "max"
        ..$ args     :List of 1
        .. ..$ :List of 3
        .. .. ..$ name : chr "a"
        .. .. ..$ rel  : NULL
        .. .. ..$ alias: NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ order_bys: NULL
        ..$ alias    : NULL
        ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       $ partitions  : list()
       $ order_bys   : list()
       $ offset_expr : NULL
       $ default_expr: NULL
       $ alias       : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi TRUE

---

    Code
      rel_translate(expr(mean(a, na.rm = TRUE)), df, need_window = TRUE)
    Output
      List of 6
       $ expr        :List of 4
        ..$ name     : chr "mean"
        ..$ args     :List of 1
        .. ..$ x:List of 3
        .. .. ..$ name : chr "a"
        .. .. ..$ rel  : NULL
        .. .. ..$ alias: NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ order_bys: NULL
        ..$ alias    : NULL
        ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       $ partitions  : list()
       $ order_bys   : list()
       $ offset_expr : NULL
       $ default_expr: NULL
       $ alias       : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       - attr(*, "used")= chr "a"
       - attr(*, "has_window")= logi TRUE

---

    Code
      # Test error when na.rm = FALSE in window functions
      rel_translate(expr(sum(a, na.rm = FALSE)), df, need_window = TRUE)
    Condition
      Error:
      ! `sum(na.rm = FALSE)` not supported in window functions
      i Use `sum(na.rm = TRUE)` after checking for missing values

---

    Code
      rel_translate(expr(mean(a, na.rm = FALSE)), df, need_window = TRUE)
    Condition
      Error:
      ! `mean(na.rm = FALSE)` not supported in window functions
      i Use `mean(na.rm = TRUE)` after checking for missing values

# n() in window functions

    Code
      # n() as window function (no partition)
      rel_translate(expr(n()), df, need_window = TRUE)
    Output
      List of 4
       $ name     : chr "r_base::as.integer"
       $ args     :List of 1
        ..$ :List of 6
        .. ..$ expr        :List of 4
        .. .. ..$ name     : chr "count_star"
        .. .. ..$ args     : list()
        .. .. ..$ order_bys: NULL
        .. .. ..$ alias    : NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        .. ..$ partitions  : list()
        .. ..$ order_bys   : list()
        .. ..$ offset_expr : NULL
        .. ..$ default_expr: NULL
        .. ..$ alias       : NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       $ order_bys: NULL
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr(0) 
       - attr(*, "has_window")= logi TRUE

---

    Code
      # n() as window function with partition
      rel_translate(expr(n()), df, need_window = TRUE, partition = "b")
    Output
      List of 4
       $ name     : chr "r_base::as.integer"
       $ args     :List of 1
        ..$ :List of 6
        .. ..$ expr        :List of 4
        .. .. ..$ name     : chr "count_star"
        .. .. ..$ args     : list()
        .. .. ..$ order_bys: NULL
        .. .. ..$ alias    : NULL
        .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
        .. ..$ partitions  :List of 1
        .. .. ..$ :List of 3
        .. .. .. ..$ name : chr "b"
        .. .. .. ..$ rel  : NULL
        .. .. .. ..$ alias: NULL
        .. .. .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        .. ..$ order_bys   : list()
        .. ..$ offset_expr : NULL
        .. ..$ default_expr: NULL
        .. ..$ alias       : NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_window" "relational_relexpr"
       $ order_bys: NULL
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr(0) 
       - attr(*, "has_window")= logi TRUE

# rel_find_call() success paths

    Code
      # Success: Translate base function
      rel_find_call(quote(mean), env)
    Output
      [1] "base" "mean"

---

    Code
      # Success: Translate dplyr::n() function
      # https://github.com/tidyverse/dplyr/pull/7046
      rel_find_call(quote(n), env)
    Output
      [1] "dplyr" "n"    

---

    Code
      # Success: Translate DuckDB function with 'dd$' prefix
      rel_find_call(quote(dd$ROW), env)
    Output
      [1] "dd"  "ROW"

---

    Code
      # Success: Translate stats function when stats is available
      rel_find_call(quote(sd), new_environment(parent = asNamespace("stats")))
    Output
      [1] "stats" "sd"   

---

    Code
      # Success: Translate lubridate function
      rel_find_call(quote(lubridate::wday), env)
    Output
      [1] "lubridate" "wday"     

---

    Code
      # Success: Translate lubridate function when exported
      rel_find_call(quote(wday), new_environment(list(wday = lubridate::wday)))
    Output
      [1] "lubridate" "wday"     

# rel_find_call() error paths

    Code
      # Error: Can't translate function with invalid '::' structure
      rel_find_call(quote(pkg::""), env)
    Condition
      Error:
      ! Can't translate function `pkg::""()`.

---

    Code
      # Error: Can't translate function with invalid '::' components
      rel_find_call(call("::", "pkg", 123), env, env)
    Condition
      Error:
      ! Can't translate function `"pkg"::123()`.

---

    Code
      # Error: No translation for unknown function
      rel_find_call(quote(unknown_function), env)
    Condition
      Error:
      ! Can't translate function `unknown_function()`.
      i If DuckDB has an equivalent function, call it with the `dd$` escape hatch, e.g. `dd$fun(...)`; see `vignette("duckdb")`.

---

    Code
      # Error: No translation for unknown function from some package
      rel_find_call(quote(somepkg::unknown_function), env)
    Condition
      Error:
      ! Can't translate function `somepkg::unknown_function()`.
      i If DuckDB has an equivalent function, call it with the `dd$` escape hatch, e.g. `dd$fun(...)`; see `vignette("duckdb")`.

---

    Code
      # Error: Function not found in the environment
      rel_find_call(quote(mean), new_environment())
    Condition
      Error:
      ! Function `mean()` not found.

---

    Code
      # Error: Function does not map to the corresponding package
      rel_find_call(quote(mean), new_environment(list(mean = stats::sd)))
    Condition
      Error:
      ! Function `mean()` does not map to `base::mean()`.

# if_else with named arguments

    Code
      rel_translate(quo(if_else(a, true = b, false = c, missing = NA)), df)
    Condition
      Error:
      ! `if_else(missing = )` not supported

---

    Code
      rel_translate(quo(if_else(a, true = b, false = c, ptype = integer())), df)
    Condition
      Error:
      ! `if_else(ptype = )` not supported

# coalesce with two arguments works

    Code
      rel_translate(quo(coalesce(a, b)), df)
    Output
      List of 4
       $ name     : chr "___coalesce"
       $ args     :List of 2
        ..$ :List of 3
        .. ..$ name : chr "a"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
        ..$ :List of 3
        .. ..$ name : chr "b"
        .. ..$ rel  : NULL
        .. ..$ alias: NULL
        .. ..- attr(*, "class")= chr [1:2] "relational_relexpr_reference" "relational_relexpr"
       $ order_bys: list()
       $ alias    : NULL
       - attr(*, "class")= chr [1:2] "relational_relexpr_function" "relational_relexpr"
       - attr(*, "used")= chr [1:2] "a" "b"
       - attr(*, "has_window")= logi FALSE

# min_rank() and dense_rank() fail for unsupported input

    Code
      # Outside of mutate()
      rel_translate(quo(min_rank(a)), df)
    Condition
      Error:
      ! `min_rank()` can only be translated as a window function in `mutate()`.

---

    Code
      # Not a column
      rel_translate(quo(min_rank(b)), df, need_window = TRUE)
    Condition
      Error:
      ! `min_rank()` can only be translated if its argument is a column name.

---

    Code
      # Expression
      rel_translate(quo(dense_rank(a + 1L)), df, need_window = TRUE)
    Condition
      Error:
      ! `dense_rank()` can only be translated if its argument is a column name.

---

    Code
      # Descending
      rel_translate(quo(dense_rank(desc(a))), df, need_window = TRUE)
    Condition
      Error:
      ! `dense_rank()` can only be translated if its argument is a column name.

---

    Code
      # Classed doubles can hold NaN that DuckDB does not see as missing
      df_date <- data.frame(a = as.Date("2024-01-01") + c(1, NaN))
      rel_translate(quo(min_rank(a)), df_date, need_window = TRUE)
    Condition
      Error:
      ! `min_rank()` can't be translated for columns of class <Date>.

---

    Code
      df_difftime <- data.frame(a = as.difftime(c(1, NaN), units = "secs"))
      rel_translate(quo(dense_rank(a)), df_difftime, need_window = TRUE)
    Condition
      Error:
      ! `dense_rank()` can't be translated for columns of class <difftime>.

---

    Code
      # No argument
      rel_translate(quo(min_rank()), df, need_window = TRUE)
    Condition
      Error:
      ! `min_rank()` can only be translated if its argument is a column name.

# %in% with a list or with NA on the comparison path falls back

    Code
      rel_translate(quo(a %in% list(1, NaN)), df)
    Condition
      Error:
      ! Can't translate `%in%` with a list of values.
    Code
      rel_translate(quo((a + 1) %in% c(2, NA)), df)
    Condition
      Error:
      ! Can't translate `%in%` with `NA` in the values if the left-hand side is not a column of the same class.
    Code
      rel_translate(quo(.data$a %in% c(1, NA)), df)
    Condition
      Error:
      ! Can't translate `%in%` with `NA` in the values if the left-hand side is not a column of the same class.

# %in% with numbers, factors and other classes matches dplyr

    Code
      rel_translate(quo(d %in% dates), data)
    Condition
      Error:
      ! Can't translate `%in%` with more than 100 values of a class that differs from the left-hand side.

