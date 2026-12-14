# can construct expressions

    Code
      show_relexpr(relexpr_reference("column"))
    Output
      <relational_relexpr_reference/relational_relexpr>
        name: "column"
        rel: NULL
        alias: NULL
    Code
      show_relexpr(relexpr_constant(42))
    Output
      <relational_relexpr_constant/relational_relexpr>
        val: 42
        alias: NULL
    Code
      show_relexpr(relexpr_function("+", list(relexpr_reference("column"),
      relexpr_constant(42, alias = "fortytwo"))))
    Output
      <relational_relexpr_function/relational_relexpr>
        name: "+"
        args: list(2)
          [[1]]: <relational_relexpr_reference/relational_relexpr>
            name: "column"
            rel: NULL
            alias: NULL
          [[2]]: <relational_relexpr_constant/relational_relexpr>
            val: 42
            alias: "fortytwo"
        order_bys: NULL
        alias: NULL

# show_relexpr() shows values, classes, and names

    Code
      show_relexpr(relexpr_constant(as.Date("2024-01-01")))
    Output
      <relational_relexpr_constant/relational_relexpr>
        val: <Date> 19723
        alias: NULL
    Code
      show_relexpr(list(factor(c(x = "u", y = NA)), strings))
    Output
      list(2)
        [[1]]: <factor> c(1L, NA)
          @names: c("x", "y")
          @levels: "u"
        [[2]]: c("a\"b", NA, "<U+00E4>")

