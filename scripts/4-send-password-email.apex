System.resetPassword([SELECT Id FROM User WHERE Username LIKE 'coinit.customer.%' LIMIT 1].Id, true);
