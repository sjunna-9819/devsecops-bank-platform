package com.example.accounts;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.math.BigDecimal;
import java.util.Collection;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api")
public class AccountController {
    public record Transfer(
            @NotBlank String from,
            @NotBlank String to,
            @NotNull @Positive @Digits(integer = 9, fraction = 2) BigDecimal amount) {}

    private final AccountService service;

    public AccountController(AccountService service) {
        this.service = service;
    }

    @GetMapping("/accounts")
    public Collection<AccountService.Account> list() {
        return service.list();
    }

    @GetMapping("/accounts/{id}")
    public AccountService.Account get(@PathVariable String id) {
        return service.get(id);
    }

    @PostMapping("/transfers")
    public Collection<AccountService.Account> transfer(@Valid @RequestBody Transfer t) {
        service.transfer(t.from(), t.to(), t.amount());
        return service.list();
    }
}
