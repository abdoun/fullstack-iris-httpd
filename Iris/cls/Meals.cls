Class User.Meals Extends (%Persistent, %JSON.Adaptor)
{

Property MealID As %Integer [ Calculated, SqlComputeCode = {Set {*} = {ID} }, SqlComputed ];

Property MealNo As %Integer [ Required ];

Property Name As %String(MAXLEN = 50) [ Required ];

Property Price As %Float [ Required ];

Index Meal On MealNo [ Unique ];

Index MealName On Name [ Unique ];

XData MealSchema
{
<Mapping xmlns="http://www.intersystems.com/jsonmapping">
        
		<Property Name="MealID" />
        <Property Name="MealNo" />
        <Property Name="Name" />
        <Property Name="Price" />
      </Mapping>
}

Storage Default
{
<Data name="MealsDefaultData">
<Value name="1">
<Value>%%CLASSNAME</Value>
</Value>
<Value name="2">
<Value>MealNo</Value>
</Value>
<Value name="3">
<Value>Name</Value>
</Value>
<Value name="4">
<Value>MealSize</Value>
</Value>
<Value name="5">
<Value>Price</Value>
</Value>
</Data>
<DataLocation>^User.MealsD</DataLocation>
<DefaultData>MealsDefaultData</DefaultData>
<IdLocation>^User.MealsD</IdLocation>
<IndexLocation>^User.MealsI</IndexLocation>
<StreamLocation>^User.MealsS</StreamLocation>
<Type>%Storage.Persistent</Type>
}

}
