package com.example.accounts;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

@SpringBootTest
@AutoConfigureMockMvc
@DirtiesContext(classMode = DirtiesContext.ClassMode.BEFORE_EACH_TEST_METHOD)
class AccountControllerTest {
    @Autowired MockMvc mvc;

    private ResultActions transfer(String amount) throws Exception {
        return mvc.perform(post("/api/transfers").contentType(MediaType.APPLICATION_JSON)
                .content("{\"from\":\"ACC-1\",\"to\":\"ACC-2\",\"amount\":" + amount + "}"));
    }

    @Test void listsAccounts() throws Exception {
        mvc.perform(get("/api/accounts")).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2));
    }

    @Test void unknownAccountIs404() throws Exception {
        mvc.perform(get("/api/accounts/NOPE")).andExpect(status().isNotFound());
    }

    @Test void transferMovesMoney() throws Exception {
        transfer("500").andExpect(status().isOk()).andExpect(jsonPath("$[0].balance").value(2000.0));
    }

    @Test void negativeAmountIsRejected() throws Exception {
        transfer("-5").andExpect(status().isBadRequest());
    }

    @Test void overdraftIsRejected() throws Exception {
        transfer("999999").andExpect(status().isConflict());
    }

    @Test void readinessProbeWorks() throws Exception {
        mvc.perform(get("/actuator/health/readiness")).andExpect(status().isOk());
    }
}
