UserRole role;
List<UserRole> roles = [SELECT Id FROM UserRole WHERE DeveloperName = 'CoinIT_Bank_Manager'];
if (roles.isEmpty()) { role = new UserRole(Name = 'CoinIT Bank Manager', DeveloperName = 'CoinIT_Bank_Manager'); insert role; }
else role = roles[0];
update new User(Id = UserInfo.getUserId(), UserRoleId = role.Id);
