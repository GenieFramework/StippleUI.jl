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

@testset "DateRange parsing" begin
    using Dates
    span(dr::DateRange) = (dr.start, dr.stop)
    dr = DateRange(Date(2024, 1, 1), Date(2024, 1, 4))
    @test span(Stipple.convertvalue(R(dr), Dict{String,Any}("from" => "2024-02-03", "to" => "2024-02-05"))) == (Date(2024, 2, 3), Date(2024, 2, 5))
    @test span(Stipple.convertvalue(R(dr), "2024-02-20")) == (Date(2024, 2, 20), Date(2024, 2, 20))
    drs = Stipple.convertvalue(R([dr]), Any[Dict{String,Any}("from" => "2024-02-03", "to" => "2024-02-05"), "2024-02-20"])
    @test span.(drs) == [(Date(2024, 2, 3), Date(2024, 2, 5)), (Date(2024, 2, 20), Date(2024, 2, 20))]
end
