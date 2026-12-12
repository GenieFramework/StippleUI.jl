using Test

using StippleUI
using Stipple

@testset "Extensions" begin
    @test_throws MethodError DataTable()
    using DataFrames
    @test DataTable().data == DataFrame()

    df = DataFrame(:a => [1, 2, 3], :b => ["a", "b", "c"])
    dt = DataTable(df)
    dict = render(DataTable(df))
    dt_target = DataTable(deepcopy(df))
    empty!(dt_target.data)
    @test Stipple.convertvalue(R(dt_target), dict).data == dt.data
end

@testset "Parsers" begin
    doc_string = """<div>
        <q-input v-model="message"/>
                <br>
        <p> Message: {{message}}</p>
        <p> Vowel count: {{vowels}} vowels.</p>
    </div>"""
    
    result = """htmldiv([
        textfield("", :message, ),
        br(),
        p(
            "Message: {{message}}"
        ),
        p(
            "Vowel count: {{vowels}} vowels."
        )
    ])"""
    
    @test parse_vue_html(doc_string) == result
    
    result = """htmldiv([
        textfield("", :message, )
    
        br()
    
        p(
            "Message: {{message}}"
        )
    
        p(
            "Vowel count: {{vowels}} vowels."
        )
    ])"""
    
    @test parse_vue_html(doc_string, vec_sep = "\n\n") == result
    
    @test prettify("<template #[`body-cell-\${col}`]=props>test</template>") == "<template #[`body-cell-\${col}`]=\"props\">\n    test\n</template>"
    end

@testset "Layout tags in HTML templates" begin
    context = Module()
    Core.eval(context, :(using Stipple, StippleUI))
    template = """
    <q-layout view="hHh Lpr lff">
        <q-header><q-toolbar><q-toolbar-title>Title</q-toolbar-title></q-toolbar></q-header>
        <q-page-container><q-page>Content<q-page-sticky>Sticky</q-page-sticky><q-page-scroller>Up</q-page-scroller></q-page></q-page-container>
        <q-footer>Footer</q-footer>
    </q-layout>
    """
    html = join(Base.invokelatest(Stipple.Genie.Renderer.Html.render(template; context)))
    for tag in ["q-layout", "q-header", "q-page-container", "q-page", "q-page-sticky", "q-page-scroller", "q-footer"]
        @test occursin("<$tag", html)
    end
    @test !occursin("Error rendering element", html)
end
