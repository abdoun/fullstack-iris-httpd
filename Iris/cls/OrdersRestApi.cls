Class User.OrdersRestApi Extends %CSP.REST
{

Parameter HandleCorsRequest = 1;

/// Default the Content-Type for this application.
Parameter CONTENTTYPE = "application/json";

/// By default convert the input stream to Unicode
Parameter CONVERTINPUTSTREAM = 1;

/// The default response charset is utf-8
Parameter CHARSET = "utf-8";

/// Username with permission to manage all persons.
Parameter ADMINUSER = "abd";

ClassMethod GetSecret() As %String
{
	Set secret=##class(%SYSTEM.Util).GetEnviron("JWT_SECRET")
	If secret="" Set secret="change-this-secret"
	Quit secret
}

ClassMethod B64Url(data As %String) As %String
{
	Set encoded=##class(%SYSTEM.Encryption).Base64Encode(data)
	Set encoded=$translate(encoded,"+/","-_")
	Quit $piece(encoded,"=",1)
}

ClassMethod UnB64Url(data As %String) As %String
{
	Set len=$length(data)
	Set padded=$translate(data,"-_","+/")
	Set padded=padded_$select(len#4=2:"==",len#4=3:"=",1:"")
	Quit ##class(%SYSTEM.Encryption).Base64Decode(padded)
}

/// Subject of the validated JWT attached to the current request.
ClassMethod CurrentUsername() As %String
{
	Set auth=$get(%request.CgiEnvs("HTTP_AUTHORIZATION"))
	If $extract(auth,1,7)'="Bearer " Quit ""
	Set token=$extract(auth,8,$length(auth))
	If $length(token,".")'=3 Quit ""
	Set username=""
	Try {
		Set claims=##class(%DynamicObject).%FromJSON(..UnB64Url($piece(token,".",2)))
		Set username=claims.%Get("sub")
	}
	Catch {
		Set username=""
	}
	Quit username
}

/// PBKDF2-HMAC-SHA512 with a random 16-byte salt and 100000 iterations.
ClassMethod HashPassword(password As %String) As %String
{
	Set iterations=100000
	Set salt=##class(%SYSTEM.Encryption).GenCryptRand(16,1)
	Set hash=##class(%SYSTEM.Encryption).PBKDF2(password,iterations,salt,32,256)
	Quit "pbkdf2$"_iterations_"$"_..B64Url(salt)_"$"_..B64Url(hash)
}

ClassMethod CheckPassword(stored As %String, password As %String) As %Boolean
{
	If $piece(stored,"$",1)'="pbkdf2" Quit 0
	Set iterations=$piece(stored,"$",2)
	Set salt=..UnB64Url($piece(stored,"$",3))
	Set expected=$piece(stored,"$",4)
	Set hash=##class(%SYSTEM.Encryption).PBKDF2(password,iterations,salt,32,256)
	Quit (..B64Url(hash)=expected)
}

ClassMethod Sign(header As %String, claims As %String) As %String
{
	Set input=..B64Url(header)_"."_..B64Url(claims)
	Set signature=##class(%SYSTEM.Encryption).HMACSHA(256,input,..GetSecret())
	Quit input_"."_..B64Url(signature)
}

ClassMethod ValidateToken(auth As %String) As %Boolean
{
	If $extract(auth,1,7)'="Bearer " Quit 0
	Set token=$extract(auth,8,$length(auth))
	If $length(token,".")'=3 Quit 0
	Set header=$piece(token,".",1),claimsPart=$piece(token,".",2),signature=$piece(token,".",3)
	Set expected=..B64Url(##class(%SYSTEM.Encryption).HMACSHA(256,header_"."_claimsPart,..GetSecret()))
	If signature'=expected Quit 0
	Set valid=0
	Try {
		Set claims=##class(%DynamicObject).%FromJSON(..UnB64Url(claimsPart))
		If claims.%Get("exp") >= $ZDATETIME($ZTIMESTAMP,-2) Set valid=1
	}
	Catch {
		Set valid=0
	}
	Quit valid
}

/// Runs before every REST route. /login is public, everything else needs a JWT.
ClassMethod OnPreDispatch(pUrl As %String, pMethod As %String, Output pContinue As %Boolean) As %Status
{
	Set pContinue=1
	If pUrl="/login" Quit $$$OK
	If '..ValidateToken($get(%request.CgiEnvs("HTTP_AUTHORIZATION"))) {
		Set %response.Status=401
		Set pContinue=0
	}
	Quit $$$OK
}

/// POST /login with {"username":"...","password":"..."} -> {"token":"..."}
ClassMethod Login() As %Status
{
	If '..GetJSONFromRequest(.obj) {
		Set %response.Status=400
		Write "{""error"":""invalid json""}"
		Quit $$$OK
	}
	Set username=obj.%Get("username"),password=obj.%Get("password")
	Set user=##class(User.Persons).UsernameIndexOpen(username)
	If '$isobject(user) {
		Set %response.Status=401
		Write "{""error"":""invalid credentials""}"
		Quit $$$OK
	}
	Set stored=user.Password
	If '..CheckPassword(stored,password) {
		Set legacyMd5=##class(%SYSTEM.Encryption).Base64Encode(##class(%SYSTEM.Encryption).MD5Hash(password))
		If ((stored'=password) && (stored'=legacyMd5)) {
			Set %response.Status=401
			Write "{""error"":""invalid credentials""}"
			Quit $$$OK
		}
		Set user.Password=..HashPassword(password)
		Set upgrade=user.%Save()
	}
	Set now=$ZDATETIME($ZTIMESTAMP,-2)
	Set claims={"sub":(username),"iat":(now),"exp":(now+3600)}
	Set token=..Sign("{\""alg\"":\""HS256\"",\""typ\"":\""JWT\""}",claims.%ToJSON())
	Write {"token":(token)}.%ToJSON()
	Quit $$$OK
}

ClassMethod Test() As %Status
{
	write "Hello, Test!"
	Quit $$$OK
}

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
      <Route Url="/login" Method="POST" Call="Login"/>
      <Route Url="/test" Method="GET" Call="Test"/>
      <Route Url="/meals" Method="GET" Call="GetMeals" /> 
      <Route Url="/meal/:id" Method="GET" Call="GetMeals" /> 
      <Route Url="/newmeal" Method="POST" Call="NewMeal" /> 
      <Route Url="/meal/:id" Method="PUT" Call="EditMeal" /> 
      <Route Url="/meal/:id" Method="DELETE" Call="RemoveMeal"/>
      <Route Url="/persons" Method="GET" Call="GetPersons" /> 
      <Route Url="/person/:id" Method="GET" Call="GetPersons" /> 
      <Route Url="/newperson" Method="POST" Call="NewPerson" /> 
      <Route Url="/person/:id" Method="PUT" Call="EditPerson" /> 
      <Route Url="/person/:id" Method="DELETE" Call="RemovePerson"/>
      <Route Url="/orders" Method="GET" Call="GetOrders" /> 
      <Route Url="/order/:id" Method="GET" Call="GetOrders" /> 
      <Route Url="/neworder" Method="POST" Call="NewOrder" /> 
      <Route Url="/order/:id" Method="PUT" Call="EditOrder" /> 
      <Route Url="/order/:id" Method="DELETE" Call="RemoveOrder"/>
   </Routes>
}

/// Helper Method to extract JSON from request Body
ClassMethod GetJSONFromRequest(Output obj As %DynamicObject) As %Boolean
{
	Set ok=1
	Try
	{
		Set obj = ##class(%DynamicObject).%FromJSON(%request.Content)
	}
	Catch ex
	{
		Set ok = 0
	}
	Quit ok
}

ClassMethod ValidateJSONMeal(obj As %DynamicObject, Output error As %DynamicObject) As %Boolean
{
	Set error = {}
	
	If obj.%Get("Name") = ""
	{
		Set error.errormessage = "Name was blank"
		Quit 0
	}
	
	If obj.%Get("MealNo") = ""
	{
		Set error.errormessage = "MealNo was blank"
		Quit 0
	}
	
	If obj.%Get("Price") = ""
	{
		Set error.errormessage = "Price was blank"
		Quit 0
	}
	
	Quit 1
}

ClassMethod NewMeal() As %Status
{
	#Dim obj As %DynamicObject
	
	If '..GetJSONFromRequest(.obj)=1
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"JSON not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}	
	If '..ValidateJSONMeal(obj,.error)
	{		
		Set %response.Status = ..#HTTP400BADREQUEST
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	set output = ""
	set newMeal = ##class(User.Meals).%New()
	Set newMeal.Name = $zconvert(obj.Name,"I","UTF8")
	Set newMeal.MealNo = obj.MealNo
	Set newMeal.Price = obj.Price
	//Set newMeal = obj
	
	//do newMeal.%JSONImport(obj.%ToSJON())
	Set tSC=newMeal.%Save()
	if $$$ISERR(tSC) {
		set %response.Status=..#HTTP500INTERNALSERVERERROR
		write $System.Status.GetOneErrorText(tSC)
		Quit $$$OK
	}
	//do newMeal.%JSONExportToString(.output)
	//write output
	write newMeal.MealID
	return $$$OK
}

ClassMethod EditMeal(id As %Integer = 0) As %Status
{
	if (id < 1 || ##class(User.Meals).%ExistsId(id) = 0) 
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"ID not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	#Dim obj As %DynamicObject
	
	If '..GetJSONFromRequest(.obj)=1
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"JSON not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}	
	If '..ValidateJSONMeal(obj,.error)
	{		
		Set %response.Status = ..#HTTP400BADREQUEST
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	set output = ""
	set Meal = ##class(User.Meals).%OpenId(id)
	Set Meal.Name = obj.Name
	Set Meal.MealNo = obj.MealNo
	Set Meal.Price = obj.Price
	//Set Meal = obj
	
	set tSC=Meal.%Save()
	
	if $$$ISERR(tSC) {
		set %response.Status=..#HTTP500INTERNALSERVERERROR
		write $System.Status.GetOneErrorText(tSC)
		Quit $$$OK
	}
	
	//do Meal.%JSONExportToString(.output)
	//write output
	write id
	return $$$OK
}

ClassMethod RemoveMeal(id As %Integer = 0) As %Status
{
	if (id < 1 || ##class(User.Meals).%ExistsId(id) = 0) 
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"ID not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	set status = ""
	if ##class(User.Meals).%DeleteId(id) = 1
	{
		Set status =  {"Status":"The meal has been deleted."}
	} else {
		Set status =  {"Status":"The meal has not been deleted."}
	}
	
	
	write status.%ToJSON()
	return $$$OK
}

ClassMethod GetMeals2(id As %Integer = 0) As %Status
{
	Set tArr = []
	if (id > 0) {
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT ID FROM SQLUser.Meals where ID=?",id)
	} else {
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Meals")
	}
	
  	While rs.%Next() {
	  	Set meal = ##class(User.Meals).%OpenId(rs.%Get("ID"))
	  	Do tArr.%Push( meal.%JSONExport("MealSchema") )    	
  	}
  
  Write tArr.%ToJSON()
  Quit $$$OK
}

ClassMethod getMealsCount() As %Status
{
	Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT count(*) as ""count"" FROM SQLUser.Meals")
	do rs.%Next()
	set tArr = {"count": (rs.%Get("count"))}
	Write tArr.%ToJSON()
  	Quit $$$OK
}

ClassMethod GetMeals(id As %Integer = 0) As %Status
{
	
	if (id > 0) {		
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Meals where ID=?",id)		
		do rs.%Next()
		set tArr = {"name":(rs.%Get("Name")), "mealid":(rs.%Get("MealID")), "mealNo":(rs.%Get("MealNo")), "price":(rs.%Get("Price"))}
		
	} else {
		Set tArr = []
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Meals")
		While rs.%Next() {
    		Do tArr.%Push({	
      			"mealid":              (rs.%Get("ID")),
      			"mealNo":    		(rs.%Get("MealNo")),
      			"name":             (rs.%Get("Name")),
      			"price":            (rs.%Get("Price"))
    		})
  		}  		
	}
  Write tArr.%ToJSON()
  Quit $$$OK
}

ClassMethod GetAllMeals() As %String
{
	#dim Content As %String
	set Content = "{""status"":""0""}"
	set query = "select JSON_OBJECT('id':%ID,'MealNo':MealNo, 'Name':Name,'Price':Price) from SQLUser.Meals"
	set tStatement = ##class(%SQL.Statement).%New()
    set qStatus = tStatement.%Prepare(query)
    if qStatus'=1 {WRITE "%Prepare failed:" DO $System.Status.DisplayError(qStatus) QUIT}
	set rset = tStatement.%Execute()
	
	DO rset.%Display()

	return Content
}

ClassMethod ValidateJSONPerson(obj As %DynamicObject, Output error As %DynamicObject) As %Boolean
{
	Set error = {}
	
	If obj.%Get("Name") = ""
	{
		Set error.errormessage = "Name was blank"
		Quit 0
	}
	
	If obj.%Get("Username") = ""
	{
		Set error.errormessage = "Username was blank"
		Quit 0
	}
	
	If obj.%Get("Password") = ""
	{
		Set error.errormessage = "Password was blank"
		Quit 0
	}
	
	Quit 1
}

ClassMethod GetPersons(id As %Integer = 0) As %Status
{
	
	if (id > 0) {
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Persons where ID=?",id)
		do rs.%Next()
		set tArr = {"name":(rs.%Get("Name")), "personid":(rs.%Get("PersonID")), "username":(rs.%Get("Username"))}
	} else {
		Set tArr = []
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Persons")
		While rs.%Next() {
    		Do tArr.%Push({
      			"personid":              (rs.%Get("ID")),
      			"name":             (rs.%Get("Name")),
      			"username":    (rs.%Get("Username"))
    		})
  		}
	}
  
  Write tArr.%ToJSON()
  Quit $$$OK
}

ClassMethod NewPerson() As %Status
{
	#Dim obj As %DynamicObject
	
	If '..GetJSONFromRequest(.obj)=1
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"JSON not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}	
	If '..ValidateJSONPerson(obj,.error)
	{		
		Set %response.Status = ..#HTTP400BADREQUEST
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	Set caller=..CurrentUsername()
	If caller'=..#ADMINUSER {
		Set %response.Status=403
		Write "{""error"":""forbidden""}"
		Quit $$$OK
	}
	set output = ""
	set newPerson = ##class(User.Persons).%New()
	Set newPerson.Name = $zconvert(obj.Name,"I","UTF8")
	Set newPerson.Username = obj.Username
	Set newPerson.Password = ..HashPassword(obj.Password)
	
	
	Set tSC=newPerson.%Save()
	if $$$ISERR(tSC) {
		set %response.Status=..#HTTP500INTERNALSERVERERROR
		write $System.Status.GetOneErrorText(tSC)
		Quit $$$OK
	}
	//do newPerson.%JSONExportToString(.output)
	//write output
	write newPerson.PersonID
	return $$$OK
}

ClassMethod EditPerson(id As %Integer = 0) As %Status
{
	if (id < 1 || ##class(User.Persons).%ExistsId(id) = 0) 
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"ID not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	#Dim obj As %DynamicObject
	
	If '..GetJSONFromRequest(.obj)=1
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"JSON not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}	
	If '..ValidateJSONPerson(obj,.error)
	{		
		Set %response.Status = ..#HTTP400BADREQUEST
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	set output = ""
	set Person = ##class(User.Persons).%OpenId(id)
	Set caller=..CurrentUsername()
	If caller'=..#ADMINUSER {
		If (Person.Username'=caller) {
			Set %response.Status=403
			Write "{""error"":""forbidden""}"
			Quit $$$OK
		}
		If (obj.Username'=Person.Username) {
			Set %response.Status=403
			Write "{""error"":""forbidden: username cannot be changed""}"
			Quit $$$OK
		}
	}
	Set Person.Name = obj.Name
	Set Person.Username = obj.Username
	Set Person.Password = ..HashPassword(obj.Password)
	
	set tSC=Person.%Save()
	if $$$ISERR(tSC) {
		set %response.Status=..#HTTP500INTERNALSERVERERROR
		write $System.Status.GetOneErrorText(tSC)
		Quit $$$OK
	}
	//do Person.%JSONExportToString(.output)
	//write output
	write Person.PersonID
	return $$$OK
}

ClassMethod RemovePerson(id As %Integer = 0) As %Status
{
	if (id < 1 || ##class(User.Persons).%ExistsId(id) = 0) 
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"ID not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}
	Set target=##class(User.Persons).%OpenId(id)
	Set caller=..CurrentUsername()
	If caller'=..#ADMINUSER {
		If (target.Username'=caller) {
			Set %response.Status=403
			Write "{""error"":""forbidden""}"
			Quit $$$OK
		}
	}
	
	
	set status = ""
	if ##class(User.Persons).%DeleteId(id) = 1
	{
		Set status =  {"Status":"The person has been deleted."}
	} else {
		Set status =  {"Status":"The person has not been deleted."}
	}
	
	
	write status.%ToJSON()
	return $$$OK
}

ClassMethod GetPerson2(id As %Integer) As %Status
{
	if (id="") {
		write "[{}]"
		return 0
		}
	set meal = ##class(User.Persons).%OpenId(id)
	set jsonMeal = meal.%JSONExport()
	set jsonMeal.Id = id
	write jsonMeal.%ToJSON()
	//write meal.%JSONExport()
	kill meal
	Quit $$$OK
}

ClassMethod ValidateJSONOrder(obj As %DynamicObject, Output error As %DynamicObject) As %Boolean
{
	Set error = {}
	
	If obj.%Get("Date") = ""
	{
		Set error.errormessage = "Date was blank"
		Quit 0
	}
	
	If obj.%Get("Person") = ""
	{
		Set error.errormessage = "Person was blank"
		Quit 0
	}
	
	If obj.%Get("Meal") = ""
	{
		Set error.errormessage = "Meal was blank"
		Quit 0
	}
	
	If obj.%Get("MealSize") = ""
	{
		Set error.errormessage = "Meal size was blank"
		Quit 0
	}
	
	If obj.%Get("MealPrice") = ""
	{
		Set error.errormessage = "Meal price was blank"
		Quit 0
	}
	
	If obj.%Get("MealDressing") = ""
	{
		Set error.errormessage = "Meal dressing was blank"
		Quit 0
	}
	
	If obj.%Get("PaidMethod") = ""
	{
		Set error.errormessage = "Paid method was blank"
		Quit 0
	}
	
	
	Quit 1
}

ClassMethod GetOrders(id As %Integer = 0) As %Status
{
	Set tArr = []
	if (id > 0) {
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Orders where ID=?",id)
		do rs.%Next()
		//set person = ##class(User.Persons).%OpenId(rs.%Get("Person"))
		//set meal = ##class(User.Meals).%OpenId(rs.%Get("Meal"))
		set tArr = {
			"orderid":              (rs.%Get("ID")),
      			"date":             ($ZDATE(rs.%Get("Date"),3)),
      			"person":    (rs.%Get("Person")),
      			"meal":            (rs.%Get("Meal")),
      			"mealsize":  (rs.%Get("MealSize")),
      			"mealprice": (rs.%Get("MealPrice")),
      			"mealdressing": (rs.%Get("MealDressing")),
      			"paidmethod": (rs.%Get("PaidMethod"))
      		}
	} else {
		Set rs = ##class(%SQL.Statement).%ExecDirect(,"SELECT * FROM SQLUser.Orders")
		While rs.%Next() {
			//set person = ##class(User.Persons).%OpenId(rs.%Get("Person"))
    		//set meal = ##class(User.Meals).%OpenId(rs.%Get("Meal"))
			Do tArr.%Push({
      			"orderid":              (rs.%Get("ID")),
      			"date":             ($ZDATE(rs.%Get("Date"),3)),
      			"person":    (rs.%Get("Person")),
      			"meal":            (rs.%Get("Meal")),
      			"mealsize":  (rs.%Get("MealSize")),
      			"mealprice": (rs.%Get("MealPrice")),
      			"mealdressing": (rs.%Get("MealDressing")),
      			"paidmethod": (rs.%Get("PaidMethod"))
    		})
  		}
	}
  
  Write tArr.%ToJSON()
  Quit $$$OK
}

ClassMethod NewOrder() As %Status
{
	#Dim obj As %DynamicObject
	
	If '..GetJSONFromRequest(.obj)=1
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"JSON not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}	
	If '..ValidateJSONOrder(obj,.error)
	{		
		Set %response.Status = ..#HTTP400BADREQUEST
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	set output = ""
	set newOrder = ##class(User.Orders).%New()
	Set newOrder.Date = $ZDATEH(obj.Date,15)
	Set newOrder.Person = ##class(User.Persons).%OpenId(obj.Person)
	Set newOrder.Meal = ##class(User.Meals).%OpenId(obj.Meal)
	Set newOrder.MealSize = obj.MealSize
	Set newOrder.MealPrice = obj.MealPrice
	//Set newOrder.MealDressing = $zconvert(obj.MealDressing,"I","UTF8")
	Set newOrder.MealDressing = obj.MealDressing
	Set newOrder.PaidMethod = obj.PaidMethod
	
	
	Set tSC=newOrder.%Save()
	if $$$ISERR(tSC) {
		set %response.Status=..#HTTP500INTERNALSERVERERROR
		write $System.Status.GetOneErrorText(tSC)
		Quit $$$OK
	}	
	//do newOrder.%JSONExportToString(.output)
	//write output
	write newOrder.OrderID
	return $$$OK
}

ClassMethod EditOrder(id As %Integer = 0) As %Status
{
	if (id < 1 || ##class(User.Orders).%ExistsId(id) = 0) 
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"ID not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	#Dim obj As %DynamicObject
	
	If '..GetJSONFromRequest(.obj)=1
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"JSON not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}	
	If '..ValidateJSONOrder(obj,.error)
	{		
		Set %response.Status = ..#HTTP400BADREQUEST
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	set output = ""
	set Order = ##class(User.Orders).%OpenId(id)
	Set Order.Date = $ZDATEH(obj.Date,15)
	Set Order.Person = ##class(User.Persons).%OpenId(obj.Person)
	Set Order.Meal = ##class(User.Meals).%OpenId(obj.Meal)
	Set Order.MealSize = obj.MealSize
	Set Order.MealPrice = obj.MealPrice
	Set Order.MealDressing = obj.MealDressing
	Set Order.PaidMethod = obj.PaidMethod
	
	set tSC=Order.%Save()
	if $$$ISERR(tSC) {
		set %response.Status=..#HTTP500INTERNALSERVERERROR
		write $System.Status.GetOneErrorText(tSC)
		Quit $$$OK
	}
	//do Order.%JSONExportToString(.output)
	//write output
	write Order.OrderID
	return $$$OK
}

ClassMethod RemoveOrder(id As %Integer = 0) As %Status
{
	if (id < 1 || ##class(User.Orders).%ExistsId(id) = 0) 
	{
		Set %response.Status = ..#HTTP400BADREQUEST
		Set error =  {"Errormessage":"ID not found"}
		Write error.%ToJSON()
		Quit $$$OK
	}
	
	
	set status = ""
	if ##class(User.Orders).%DeleteId(id) = 1
	{
		Set status =  {"Status":"The order has been deleted."}
	} else {
		Set status =  {"Status":"The order has not been deleted."}
	}
	
	
	write status.%ToJSON()
	return $$$OK
}

}
