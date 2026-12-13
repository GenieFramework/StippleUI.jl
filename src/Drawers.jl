module Drawers

using Stipple, StippleUI, StippleUI.API
import ..Genie.Renderer.Html: HTMLString, normal_element, register_normal_element

export drawer

register_normal_element("q__drawer", context = @__MODULE__)

"""
    drawer(args...; kwargs...)

The `drawer` component is the sidebar of a `StippleUI.layout`. Bind it to a `Bool`
field with `fieldname` to open and close it from the model or from a button.

----------
### Example
----------

### Model

```julia
@app begin
    @in drawer = true
    @in view = "sales"
end
```

### View

```julia
StippleUI.layout(view = "hHh Lpr lFf", [
    quasar(:header, toolbar([
        btn(flat = true, round = true, dense = true, icon = "menu", @click("drawer = !drawer")),
        toolbartitle("My dashboards")
    ])),
    drawer(fieldname = :drawer, side = "left", bordered = true, [
        list([
            item(clickable = true, @click("view = 'sales'"), [item_section(icon("bar_chart"), :avatar), item_section("Sales")]),
            item(clickable = true, @click("view = 'costs'"), [item_section(icon("payments"), :avatar), item_section("Costs")])
        ])
    ]),
    page_container(StippleUI.page(class = "q-pa-md", [
        htmldiv(@if("view == 'sales'"), h4("Sales dashboard")),
        htmldiv(@if("view == 'costs'"), h4("Costs dashboard"))
    ]))
])
```

----------
### Arguments
----------

1. Behavior
    * `fieldname::Symbol` - Model field (`Bool`) that controls whether the drawer is open
    * `side::String` - Side to attach to ex. `"left"`, `"right"`
    * `overlay::Bool` - Puts drawer into overlay mode (does not occupy space on screen, narrowing the page)
    * `behavior::String` - Overrides the default dynamic mode into which the drawer is put on ex. `"default"`, `"desktop"`, `"mobile"`
    * `showifabove::Bool` - Keep the drawer open on wide screens when the layout first renders
2. Style
    * `bordered::Bool` - Applies a default border to the component
    * `elevated::Bool` - Adds a default shadow
    * `mini::Bool` - Puts drawer into mini mode
    * `dark::Bool` - Notify the component that the background is a dark color
"""
function drawer(args...; kwargs...)
  q__drawer(args...; kw(kwargs)...)
end

end
