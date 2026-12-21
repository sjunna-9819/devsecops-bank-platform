package com.example.accounts;

import java.math.BigDecimal;
import java.util.Collection;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

/** In-memory store: the point of this project is the delivery platform, not the database. */
@Service
public class AccountService {
    public record Account(String id, String name, BigDecimal balance) {}

    private final Map<String, Account> accounts = new TreeMap<>(Map.of(
            "ACC-1", new Account("ACC-1", "Chequing", new BigDecimal("2500.00")),
            "ACC-2", new Account("ACC-2", "Savings", new BigDecimal("10000.00"))));

    public synchronized Collection<Account> list() {
        return java.util.List.copyOf(accounts.values());
    }

    public synchronized Account get(String id) {
        Account account = accounts.get(id);
        if (account == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Unknown account");
        }
        return account;
    }

    public synchronized void transfer(String from, String to, BigDecimal amount) {
        Account source = get(from);
        Account target = get(to);
        if (from.equals(to)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Accounts must differ");
        }
        if (source.balance().compareTo(amount) < 0) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Insufficient funds");
        }
        accounts.put(from, new Account(from, source.name(), source.balance().subtract(amount)));
        accounts.put(to, new Account(to, target.name(), target.balance().add(amount)));
    }
}
